import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from typing import override
import unittest
from unittest.mock import patch


ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
CHECKER = ROOT / "scripts/check_opencl.py"
ANALYSIS = "crates/svpflow1/src/analyse/gpu.rs"
RENDER = "crates/svpflow2/src/gpu.rs"
VALID = "kernel void test() {}"
UNUSED = "kernel void test() { int unused = 0; }"


class OpenCLTests(unittest.TestCase):
    @override
    def setUp(self) -> None:
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.source = Path(directory.name) / "source"
        self.tree = Path(directory.name) / "engine"
        for root in (self.source, self.tree):
            self.write_kernels(root)

    def write_kernels(self, root: Path, compact: str = VALID, kernel: str = VALID, render: str = VALID) -> None:
        for name, body in (
            (ANALYSIS, f'const COMPACT: &str = r"{compact}\n";\nconst KERNEL: &str = r"{kernel}\n";\n'),
            (RENDER, f'const KERNEL_SRC: &str = r"{render}\n";\n'),
        ):
            target = root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(body)

    def check(self) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, "-B", "-Werror", CHECKER, self.source, self.tree],
            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60
        )

    def rejects(self, reason: str) -> None:
        result = self.check()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(reason, result.stdout)

    def test_upstream_warning_moves_but_cannot_cover_an_inserted_copy(self) -> None:
        self.write_kernels(self.source, kernel=UNUSED)
        self.write_kernels(self.tree, kernel="\n" + UNUSED)
        result = self.check()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("upstream", result.stdout)
        self.write_kernels(self.tree, kernel=UNUSED + "\n" + UNUSED.replace("test", "second"))
        self.rejects("-Wunused-variable")

    def test_changed_macro_cannot_reuse_a_warning_on_an_unchanged_line(self) -> None:
        call = "kernel void test(int x) { uint u = STEP(x); (void)u; }"
        self.write_kernels(self.source, kernel="#define STEP(x) ((x) + 1u)\n" + call)
        self.write_kernels(self.tree, kernel="#define STEP(x) ((x) + 2u)\n" + call)
        self.rejects("-Wsign-conversion")

    def test_both_compact_paths_are_checked(self) -> None:
        for gate in ("defined(SAD_GATED_SATD) && SATD", "!SATD"):
            with self.subTest(gate=gate):
                self.write_kernels(self.tree, compact=f"#if {gate}\n{UNUSED}\n#else\n{VALID}\n#endif")
                self.rejects("-Wunused-variable")

    def test_rectangular_refinement_is_checked(self) -> None:
        self.write_kernels(self.tree, kernel=f"#if W == 16 && H == 8\n{UNUSED}\n#else\n{VALID}\n#endif")
        self.rejects("-Wunused-variable")

    def test_render_modes_reject_implicit_precision_loss(self) -> None:
        for gate in ("defined(CUBIC_FIELD_16) && CUBIC_FIELD_16 && defined(UV_PAIR) && UV_PAIR",
                     "defined(CUBIC) && CUBIC && (!defined(UV_PAIR) || !UV_PAIR)",
                     "defined(BLEND) && BLEND && defined(DEPTH) && DEPTH == 10",
                     "defined(BLEND) && BLEND && defined(DEPTH) && DEPTH == 16",
                     "defined(DEPTH) && DEPTH > 8", "defined(FAST_GPU) && FAST_GPU",
                     "defined(BLEND) && BLEND && defined(FAST_OCC) && FAST_OCC"):
            with self.subTest(gate=gate):
                kernel = "kernel void test(int x) { float value = x; (void)value; }"
                self.write_kernels(self.tree, render=f"#if {gate}\n{kernel}\n#else\n{VALID}\n#endif")
                self.rejects("-Wimplicit-int-float-conversion")

    def test_bad_function_cast_is_fatal(self) -> None:
        self.write_kernels(self.tree, kernel="kernel void test() { (void)(uchar)round(1.0f); }")
        self.rejects("-Wbad-function-cast")

    def test_type_error_is_fatal(self) -> None:
        self.write_kernels(self.tree, compact="kernel void test() { missing(); }")
        self.rejects("error:")

    def test_inserted_suppression_is_fatal(self) -> None:
        self.write_kernels(self.tree, compact="#pragma clang diagnostic push\n" + VALID)
        self.rejects("OpenCL directive")

    def test_incomplete_coverage_is_fatal(self) -> None:
        (self.tree / RENDER).write_text("")
        self.rejects("OpenCL coverage")

    def test_unreviewed_raw_buffer_access_is_fatal(self) -> None:
        self.write_kernels(self.tree, kernel="kernel void test(global int *dst, int i) { dst[i] = 0; }")
        self.rejects("-Wunsafe-buffer-usage")

    def test_radius_three_has_room_for_the_predictor(self) -> None:
        from check_opencl import analyze, kernels

        engine = Path(os.environ["OPEN_SVPFLOW_ENGINE"])
        program = kernels(engine)[ANALYSIS, "KERNEL"]
        capacity = b"\n#if MAX_SLOTS != 50\n#error Invalid predictor and search capacity\n#endif\n"
        analyze(ANALYSIS, program + capacity, "W=8 H=8 RECORD=12 S=1 SATD=0")

    def test_buffer_review_requires_both_the_host_guard_and_compiler_diagnostic(self) -> None:
        import check_opencl

        engine = Path(os.environ["OPEN_SVPFLOW_ENGINE"])
        for root, target in ((engine.parent / "source", self.source), (engine, self.tree)):
            shutil.copyfile(root / RENDER, target / RENDER)
        host = Path("crates/svpflow2/src/gpu/render.rs")
        (self.tree / host).parent.mkdir()
        shutil.copyfile(engine / host, self.tree / host)
        result = self.check()
        self.assertEqual(result.returncode, 0, result.stdout)
        self.assertIn("reviewed", result.stdout)
        weakened = tuple(flag for flag in check_opencl.FLAGS if flag != "-Wunsafe-buffer-usage")
        with patch.object(check_opencl, "FLAGS", weakened), self.assertRaisesRegex(ValueError, "Missing OpenCL"):
            check_opencl.check_opencl(self.source, self.tree)
        (self.tree / host).write_text("")
        self.rejects("-Wunsafe-buffer-usage")


if __name__ == "__main__":
    unittest.main()
