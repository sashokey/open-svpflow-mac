from pathlib import Path
import os
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))


class RustPolicyTests(unittest.TestCase):
    def test_warnings_cannot_grow_or_move_their_end_to_changed_code(self) -> None:
        from check_rust import Diagnostic, diagnostic, new_diagnostics

        def warning(count: int, end: int, column: int = 2) -> Diagnostic:
            event: dict[str, object] = {
                "target": {"name": "engine"},
                "message": {
                    "level": "warning",
                    "code": {"code": "clippy::too_many_arguments"},
                    "message": f"too many arguments ({count}/7)",
                    "spans": [{"file_name": "lib.rs", "line_start": 3, "column_start": 1,
                               "line_end": end, "column_end": column, "is_primary": True}],
                },
            }
            issue = diagnostic(event)
            assert issue is not None
            return issue

        mapping = {"lib.rs": {3: 3, 10: 9}}
        original = warning(10, 9)
        self.assertFalse(new_diagnostics([original], [warning(9, 10)], mapping))
        self.assertFalse(new_diagnostics([original], [warning(10, 10)], mapping))
        for issue in (warning(11, 10), warning(10, 11), warning(10, 10, 3), warning(9, 11)):
            with self.subTest(issue=issue):
                self.assertTrue(new_diagnostics([original], [issue], mapping) == [issue])
        self.assertEqual(len(new_diagnostics([original], [warning(9, 10), warning(9, 10)], mapping)), 1)

    def test_smaller_dead_method_groups_must_be_strict_subsets(self) -> None:
        from check_rust import Diagnostic, Location, new_diagnostics

        sites = tuple(Location("blend.rs", n, 5) for n in range(1, 10))
        old = Diagnostic("engine", "dead_code", "multiple methods are never used", sites)
        reduced = Diagnostic("engine", "dead_code", "methods `a` and `b` are never used", sites[1:3])
        self.assertFalse(new_diagnostics([old], [reduced], {}))
        self.assertTrue(new_diagnostics([old], [reduced], {"blend.rs": {2: 2}}) == [reduced])
        self.assertTrue(new_diagnostics([old], [reduced, reduced], {}) == [reduced])
        self.assertTrue(new_diagnostics([reduced], [old], {}) == [old])

    def test_changing_only_the_body_of_an_unsafe_block_requires_review(self) -> None:
        import hashlib
        from check_rust import check_insertions, unchanged_lines

        before = {"lib.rs": b"unsafe {\n    write(ptr, 1);\n}"}
        review = {"sha256": hashlib.sha256(before["lib.rs"]).hexdigest(), "reason": "one verified byte"}
        after = {"lib.rs": b"unsafe {\n    write(ptr, 256);\n}"}
        mapping = unchanged_lines(before, after)
        self.assertTrue(mapping["lib.rs"] == {1: 1, 3: 3})
        with self.assertRaisesRegex(ValueError, "unsafe review"):
            check_insertions(after, mapping, {})
        with self.assertRaisesRegex(ValueError, "review required"):
            check_insertions(after, mapping, {"lib.rs": review})
        review["sha256"] = hashlib.sha256(after["lib.rs"]).hexdigest()
        check_insertions(after, mapping, {"lib.rs": review})

    def test_compiler_warnings_and_missing_gpu_cannot_pass_verification(self) -> None:
        from engine import cargo_environment
        from toolchain import build_environment

        class LocalCargo:
            cargo = Path("/toolchain/bin/cargo")
            env = build_environment(Path("/work"), cargo.parents[1])

        environment = cargo_environment(Path("/work/engine"), LocalCargo())
        self.assertIn("-Dwarnings", environment["CARGO_ENCODED_RUSTFLAGS"].split("\x1f"))
        self.assertEqual(environment.get("OPEN_SVPFLOW_REQUIRE_TEST_GPU"), "1")

    def test_new_msrv_warnings_are_fatal_even_for_atomic_updates(self) -> None:
        from check_rust import Diagnostic, Location, new_diagnostics

        location = Location("crates/svpflow2/src/gpu.rs", 1, 44)
        issue = Diagnostic("svpflow2_vs", "clippy::incompatible_msrv", "unreviewed call", (location,))
        self.assertTrue(new_diagnostics([], [issue], {}) == [issue])

    def test_inserted_unsafe_or_dynamic_type_needs_review(self) -> None:
        import check_rust

        for line in (b"unsafe { transfer(data) }", b"type Lost = Box<dyn std::any::Any>;",
                     b"#[allow(clippy::unwrap_used)]", b"#[expect(unused)]",
                     b"#[cfg_attr(test, allow(unused))]"):
            with self.subTest(line=line), self.assertRaises(ValueError):
                check_rust.check_insertions({"lib.rs": line}, {"lib.rs": {}}, {})

    def test_missing_or_unexpected_feature_sets_are_fatal(self) -> None:
        from check_rust import diagnostics, expected_features

        with self.assertRaisesRegex(ValueError, "target"):
            diagnostics(b'{"reason":"build-finished","success":true}', expected_features(()))

    def test_forced_lint_reports_real_unwrap_even_behind_an_allow(self) -> None:
        from check_rust import clippy_arguments, diagnostics

        cargo = Path(os.environ["RUSTC"]).with_name("cargo")
        clippy = Path(os.environ["OPEN_SVPFLOW_CHECKS"]) / "clippy/bin"
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "src").mkdir()
            (root / "Cargo.toml").write_text('[package]\nname="probe"\nversion="1.0.0"\nedition="2024"\n')
            (root / "src/lib.rs").write_text(
                "#![allow(clippy::unwrap_used)]\npub fn value(x: Option<i32>) -> i32 { x.unwrap() }\n"
            )
            env = dict(os.environ, PATH=f"{clippy}:{cargo.parent}:/usr/bin:/bin", CARGO=str(cargo),
                       DYLD_FALLBACK_LIBRARY_PATH=str(cargo.parent.parent / "lib"))
            subprocess.run([cargo, "generate-lockfile", "--offline"], cwd=root, env=env, check=True)
            for release in (False, True):
                result = subprocess.run([cargo, *clippy_arguments(release, ())], cwd=root, env=env,
                                        capture_output=True, timeout=60, check=True)
                codes = {issue.code for issue in diagnostics(result.stdout)}
                self.assertIn("clippy::unwrap_used", codes)

    def test_existing_warning_moves_but_inserted_duplicate_fails(self) -> None:
        from check_rust import Diagnostic, Location, new_diagnostics

        old = Diagnostic("engine", "clippy::unwrap_used", "unwrap", (Location("lib.rs", 5, 6),))
        moved = Diagnostic("engine", old.code, old.message, (Location("lib.rs", 7, 6),))
        added = Diagnostic("engine", old.code, old.message, (Location("lib.rs", 6, 6),))
        mapping = {"lib.rs": {7: 5}}
        self.assertFalse(new_diagnostics([old], [moved], mapping))
        self.assertEqual(new_diagnostics([old], [added, moved], mapping).pop(), added)
        self.assertEqual(len(new_diagnostics([old], [moved, moved], mapping)), 1)

    def test_new_warning_on_unchanged_line_and_changed_macro_call_fail(self) -> None:
        from check_rust import Diagnostic, Location, new_diagnostics

        anchor = Location("mod.rs", 4, 5)
        old = Diagnostic("engine", "unsafe", "first", (anchor,))
        added = Diagnostic("engine", "unsafe", "second", (anchor,))
        expanded = Diagnostic("engine", "unsafe", "first", (anchor, Location("lib.rs", 8, 3)))
        problems = new_diagnostics([old], [added, expanded], {"mod.rs": {4: 4}, "lib.rs": {}})
        self.assertEqual(len(problems), 2)

    def test_bad_or_incomplete_cargo_reports_are_fatal(self) -> None:
        from check_rust import diagnostics

        for report in (b"", b"invalid", b'{"reason":"build-finished","success":false}',
                       b'{"reason":"compiler-message","message":{"level":"error"}}',
                       b'{"reason":"compiler-message","message":{"level":"warning","spans":[]}}'):
            with self.subTest(report=report), self.assertRaises(ValueError):
                diagnostics(report)

    def test_all_targets_and_lint_flags_are_effective(self) -> None:
        from check_rust import clippy_arguments

        for release in (False, True):
            args = clippy_arguments(release, ())
            self.assertEqual("--release" in args, release)
            for flag in ("--workspace", "--all-targets", "--no-deps", "--locked", "--offline", "--message-format=json"):
                self.assertIn(flag, args)
            for lint in ("clippy::all", "clippy::pedantic", "clippy::unwrap_used", "clippy::expect_used",
                         "unsafe-op-in-unsafe-fn", "deprecated", "dead-code", "clippy::as_underscore", "clippy::dbg_macro", "clippy::todo",
                         "clippy::unimplemented", "clippy::panic", "clippy::unreachable"):
                self.assertIn(lint, args)
                self.assertEqual(args[args.index(lint) - 1], "--force-warn")


if __name__ == "__main__":
    unittest.main()
