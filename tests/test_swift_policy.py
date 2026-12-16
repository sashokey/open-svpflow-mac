import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
from typing import override
import unittest


PACKAGE = Path(__file__).resolve().parents[1] / "macos"
CORE = "Sources/OpenSVPflowCore/Fixture.swift"
UI_TEST = "Tests/OpenSVPflowUITests/Fixture.swift"
PLUGIN = "Plugins/SwiftPolicy/Plugin.swift"
CHECKER = "Tools/CheckSwift.swift"
APPROVED = "final class Approved: @unchecked Sendable"


class RuntimePolicyTests(unittest.TestCase):
    def test_pipe_io_passes_memory_safety_check(self) -> None:
        core = PACKAGE / "Sources/OpenSVPflowCore"
        with tempfile.TemporaryDirectory() as cache:
            result = subprocess.run(
                ["/usr/bin/xcrun", "swiftc", "-typecheck", "-parse-as-library", "-swift-version", "6",
                 "-strict-memory-safety", "-strict-concurrency=complete", "-warnings-as-errors",
                 "-require-explicit-sendable", "-enforce-exclusivity=checked",
                 "-enable-upcoming-feature", "ExistentialAny", "-module-cache-path", cache, core / "Runtime.swift", core / "JSONValue.swift"],
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=120
            )
        self.assertEqual(result.returncode, 0, result.stdout)


class SwiftPolicyTests(unittest.TestCase):
    @override
    def setUp(self) -> None:
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.package = self.root / "macos"
        excluded = {".build", ".swiftpm", "Sources", "Tests", "Localizations"}

        def ignore(_directory: str, names: list[str]) -> set[str]:
            return excluded.intersection(names)

        shutil.copytree(PACKAGE, self.package, ignore=ignore)
        (self.package / "SwiftExceptions.json").write_text("[]")
        for path in (CORE, "Sources/OpenSVPflow/main.swift", "Tests/OpenSVPflowCoreTests/Fixture.swift", UI_TEST):
            source = self.package / path
            source.parent.mkdir(parents=True)
            source.write_text("struct Placeholder {}\n")

    def swift(self, action: str, *options: str, env: dict[str, str] | None = None) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            ["/usr/bin/xcrun", "swift", action, "--package-path", self.package,
             "--scratch-path", self.root / "scratch", *options],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=120, env=env
        )

    def assert_rejected(self, result: subprocess.CompletedProcess[str], *details: str) -> None:
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("error: Swift policy:", result.stdout)
        for detail in details:
            self.assertIn(detail, result.stdout)

    def test_memory_safety_in_all_configurations(self) -> None:
        for configuration in ("debug", "release"):
            result = self.swift("build", "--build-tests", "-c", configuration, "-v")
            self.assertEqual(result.returncode, 0, result.stdout)
            lines = result.stdout.replace("\\=", "=").splitlines()
            required = ("-swift-version 6", "-strict-memory-safety", "-strict-concurrency=complete",
                        "-warnings-as-errors", "-require-explicit-sendable", "-enforce-exclusivity=checked",
                        "-enable-upcoming-feature ExistentialAny")
            for name in ("OpenSVPflow", "OpenSVPflowCore", "OpenSVPflowCoreTests", "OpenSVPflowUITests"):
                with self.subTest(target=name, configuration=configuration):
                    commands = [line for line in lines
                                if f"-module-name {name} " in line and "/swiftc " in line]
                    self.assertTrue(commands, name)
                    for line in commands:
                        for flag in required:
                            self.assertIn(flag, line)
            command = next(line for line in lines if "xcrun swift " in line and CHECKER in line)
            for flag in required:
                self.assertIn(flag, command)

    def test_memory_safety_probes(self) -> None:
        for path in (CORE, "Sources/OpenSVPflow/main.swift", "Tests/OpenSVPflowCoreTests/Fixture.swift",
                     UI_TEST, PLUGIN, CHECKER, "Package.swift"):
            file = self.package / path
            original = file.read_text()
            with self.subTest(path=path):
                file.write_text(original + "\nfunc probe(_ p: UnsafePointer<Int>) -> Int { p.pointee }\n")
                try:
                    result = self.swift("build", "--build-tests")
                    self.assertNotEqual(result.returncode, 0, result.stdout)
                    self.assertIn("StrictMemorySafety", result.stdout)
                finally:
                    file.write_text(original)

    def test_rejects_erasure_and_unreviewed_unsafe_but_accepts_existentials(self) -> None:
        file = self.package / CORE
        file.write_text('func accept(_ e: any Error) -> String { "Any unsafe" }\n')
        result = self.swift("build")
        self.assertEqual(result.returncode, 0, result.stdout)
        for source, reason in (
            ("typealias Hidden = [String: Any]", "Any"),
            ("func probe() { unsafe print(0) }", "unsafe"),
            ("@unsafe func probe() {}", "@unsafe"),
            ("@safe func probe() {}", "@safe"),
        ):
            with self.subTest(source=source):
                file.write_text("#if false\n" + source + "\n#endif\n")
                self.assert_rejected(self.swift("build"), CORE, reason)

    def test_forced_operations_fail_but_negation_and_inequality_pass(self) -> None:
        file = self.package / CORE
        file.write_text('func valid(_ flag: Bool, _ n: Int) -> Bool { !flag && n != 0 }\n')
        result = self.swift("build")
        self.assertEqual(result.returncode, 0, result.stdout)
        for expression in (
            "func read(_ value: Int?) -> Int { value! }",
            "struct Box { var x: Int! }",
            "func read(_ value: any Error) -> Int { value as! Int }",
            "func read(_ operation: () throws -> Int) -> Int { try! operation() }",
            "struct Box { init!() {} }",
        ):
            with self.subTest(expression=expression):
                file.write_text("#if false\n" + expression + "\n#endif\n")
                self.assert_rejected(self.swift("build"), CORE, "forced")

    def test_requires_unconditional_safety_settings(self) -> None:
        manifest = self.package / "Package.swift"
        source = manifest.read_text()
        for setting in ('"-strict-concurrency=complete", ', ', "-enforce-exclusivity=checked"',
                        '"-require-explicit-sendable", ', '.enableUpcomingFeature("ExistentialAny"),'):
            with self.subTest(setting=setting):
                self.assertIn(setting, source)
                manifest.write_text(source.replace(setting, ""))
                self.assert_rejected(self.swift("build"), "Package.swift")

    def test_implicit_existential_fails_typechecking(self) -> None:
        (self.package / CORE).write_text("func decode(_ input: Decoder) {}\n")
        result = self.swift("build")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("any Decoder", result.stdout)

    def test_requires_justification_for_unsafe_approvals(self) -> None:
        (self.package / CORE).write_text(APPROVED + " {}\n")
        for reason in ("", "  "):
            approval = dict(file=CORE, declaration=APPROVED, kind="@unchecked Sendable", reason=reason)
            approvals = [approval]
            (self.package / "SwiftExceptions.json").write_text(json.dumps(approvals))
            self.assert_rejected(self.swift("build"), "justification")

    def test_warnings_fail_in_every_target(self) -> None:
        for folder in ("Sources", "Tests"):
            for path in (self.package / folder).rglob("*.swift"):
                name = path.parent.name
                with self.subTest(target=name):
                    path.write_text(f'#warning("probe-{name}")\n')
                    configuration = "release" if name.endswith("Tests") else "debug"
                    try:
                        result = self.swift("build", "--target", name, "-c", configuration)
                    finally:
                        path.write_text("struct Placeholder {}\n")
                    self.assertNotEqual(result.returncode, 0, result.stdout)
                    self.assertRegex(result.stdout, rf"error: .*probe-{name}\b")

    def test_inferred_foundation_erasure_requires_typed_decoding(self) -> None:
        file = self.package / CORE
        file.write_text("import Foundation\nfunc checked(_ data: Data) throws -> [String] {\n"
                        "    try JSONDecoder().decode([String].self, from: data)\n}\n")
        result = self.swift("build")
        self.assertEqual(result.returncode, 0, result.stdout)
        for expression in (
            "try JSONSerialization.jsonObject(with: data)",
            "try Foundation.PropertyListSerialization.propertyList(from: data, format: nil)",
            'UserDefaults.standard.object(forKey: "payload")',
        ):
            with self.subTest(expression=expression):
                file.write_text("import Foundation\nfunc probe(_ data: Data) throws {\n"
                                f"    let value = {expression}\n    _ = value\n}}\n")
                self.assert_rejected(self.swift("build"), CORE, "Any")

    def test_build_tool_plugin_cannot_introduce_warnings(self) -> None:
        plugin = self.package / PLUGIN
        with plugin.open("a") as source:
            source.write('\n#warning("probe-SwiftPolicy")\n')
        result = self.swift("build")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertRegex(result.stdout, r"error: .*probe-SwiftPolicy\b")

    def test_checker_and_plugin_are_both_checked_on_incremental_builds(self) -> None:
        baseline = self.swift("build")
        self.assertEqual(baseline.returncode, 0, baseline.stdout)
        for path in (CHECKER, PLUGIN):
            file = self.package / path
            original = file.read_text()
            for action, declaration in (
                ("build", "final class Unapproved: @unchecked Sendable {}"),
                ("test", "@diagnose(DeprecatedDeclaration, as: ignored) struct Unapproved {}"),
            ):
                with self.subTest(path=path, declaration=declaration):
                    file.write_text(original + "\n#if false\n" + declaration + "\n#endif\n")
                    try:
                        self.assert_rejected(self.swift(action), path, "Unapproved")
                    finally:
                        file.write_text(original)

    def test_plugin_uses_swift_libraries_selected_by_developer_dir(self) -> None:
        developer = subprocess.check_output(["/usr/bin/xcode-select", "--print-path"], text=True).strip()
        env = dict(os.environ, DEVELOPER_DIR=developer)
        compiler = subprocess.check_output(["/usr/bin/xcrun", "--find", "swiftc"], env=env, text=True)
        selected = self.root / "Selected Toolchain" / "usr"
        selected.parent.mkdir()
        selected.symlink_to(Path(compiler.strip()).parents[1])
        selector = self.root / "xcrun"
        selector.write_text(f"""#!/bin/sh
if [ "$1" = "--find" ] && [ "$2" = "swiftc" ]; then
    test "$DEVELOPER_DIR" = "{developer}" || exit 1
    echo "{selected}/bin/swiftc"
    exit 0
fi
exec /usr/bin/xcrun "$@"
""")
        selector.chmod(0o755)
        plugin = self.package / PLUGIN
        plugin.write_text(plugin.read_text().replace('"/usr/bin/xcrun"', json.dumps(str(selector))))
        result = self.swift("build", "-v", env=env)
        self.assertEqual(result.returncode, 0, result.stdout)
        commands = [line.replace("\\ ", " ") for line in result.stdout.splitlines() if CHECKER in line]
        for path in ("host", "pm/PluginAPI"):
            expected = str(selected / "lib/swift" / path)
            self.assertTrue(any(expected in line for line in commands), expected)

    def test_build_rejects_compiler_overrides(self) -> None:
        baseline = self.swift("build")
        self.assertEqual(baseline.returncode, 0, baseline.stdout)
        for flags in (["-no-warnings-as-errors"], ["-suppress-warnings"], ["-swift-version", "5"],
                      ["-Wwarning", "DeprecatedDeclaration"], ["-strict-concurrency=minimal"],
                      ["-strict-memory-safety:migrate"], ["-enforce-exclusivity=unchecked"],
                      ["-disable-upcoming-feature", "ExistentialAny"]):
            with self.subTest(flags=flags):
                result = self.swift("build", *(item for flag in flags for item in ("-Xswiftc", flag)))
                self.assertNotEqual(result.returncode, 0, result.stdout)

    def test_equivalent_and_stricter_settings_are_accepted(self) -> None:
        (self.package / CORE).write_text(
            '#if false\n@diagnose(DeprecatedDeclaration, as: error, reason: "warning") struct Strict {}\n#endif\n'
        )
        with (self.package / "Package.swift").open("a") as manifest:
            manifest.write("""
            package.targets[0].swiftSettings?.append(.swiftLanguageMode(.v6))
            package.targets[0].swiftSettings?.append(.treatWarning("DeprecatedDeclaration", as: .error))
            package.targets[0].swiftSettings?.append(.unsafeFlags(["-D", "FEATURE"]))
            """)
        result = self.swift("build")
        self.assertEqual(result.returncode, 0, result.stdout)

    def test_package_and_per_target_overrides_are_rejected(self) -> None:
        manifest = self.package / "Package.swift"
        original = manifest.read_text()
        target = 'package.targets.first { $0.name == "OpenSVPflowUITests" }!'
        for mutation in (
            "package.swiftLanguageModes = [.v5]",
            target + ".swiftSettings = []",
            target + ".swiftSettings = [.treatAllWarnings(as: .error)]",
            target + ".swiftSettings = [.treatAllWarnings(as: .error), .strictMemorySafety(.when(configuration: .debug))]",
            target + '.swiftSettings?.append(.unsafeFlags(["-strict-concurrency=targeted"]))',
            target + '.swiftSettings?.append(.unsafeFlags(["-enforce-exclusivity=unchecked"]))',
            target + '.swiftSettings?.append(.unsafeFlags(["-disable-upcoming-feature", "ExistentialAny"]))',
            target + ".swiftSettings?.append(.swiftLanguageMode(.v5))",
            target + ".swiftSettings?.append(.treatAllWarnings(as: .warning))",
            target + '.swiftSettings?.append(.treatWarning("DeprecatedDeclaration", as: .warning))',
            target + '.swiftSettings?.append(.unsafeFlags(["-suppress-warnings"], .when(configuration: .release)))',
            target + '.swiftSettings?.append(.unsafeFlags(["-no-warnings-as-errors"]))',
            target + '.swiftSettings?.append(.unsafeFlags(["-swift-version", "5"]))',
            target + '.swiftSettings = [.treatAllWarnings(as: .error, .when(configuration: .debug))]',
        ):
            with self.subTest(mutation=mutation):
                manifest.write_text(original + "\n" + mutation + "\n")
                self.assert_rejected(self.swift("build"), "Package.swift")

    def test_build_and_test_reject_exceptions_including_inactive_code(self) -> None:
        for action, path, source, name in (
            ("test", CORE, "final class Box: @unchecked /* gap */ Swift.Sendable {}", "Box"),
            ("build", CORE, "extension Box: @unchecked Sendable {}", "Box"),
            ("build", UI_TEST, "nonisolated( unsafe ) var shared = 1", "shared"),
            ("build", CORE, "struct State { nonisolated(unsafe) static var value = 0 }", "value"),
            ("test", UI_TEST, "@preconcurrency\nimport Foundation", "Foundation"),
            ("build", CORE, "@diagnose(DeprecatedDeclaration, as: ignored) func hide() {}", "hide"),
            ("build", CORE, "@diagnose(DeprecatedDeclaration, as: warning) struct Lower {}", "Lower"),
        ):
            with self.subTest(source=source):
                file = self.package / path
                file.write_text("#if false\n" + source + "\n#endif\n")
                try:
                    self.assert_rejected(self.swift(action), path, name)
                finally:
                    file.write_text("")

    def test_approval_is_specific_to_file_and_declaration_even_at_equal_count(self) -> None:
        approval = dict(file=CORE, declaration=APPROVED, kind="@unchecked Sendable", reason="Immutable empty fixture")
        approvals = [approval]
        (self.package / "SwiftExceptions.json").write_text(json.dumps(approvals))
        source = self.package / CORE
        source.write_text(APPROVED + ' {}\nlet text = "@preconcurrency import Foo"\n/* nonisolated(unsafe) */\n')
        result = self.swift("build")
        self.assertEqual(result.returncode, 0, result.stdout)
        source.write_text("final class Replacement: @unchecked Sendable {}\n")
        self.assert_rejected(self.swift("build"), CORE, "Replacement")
        source.write_text("nonisolated(unsafe) var replacement = 0\n")
        self.assert_rejected(self.swift("build"), CORE, "nonisolated(unsafe)", "replacement")
        source.write_text("")
        (self.package / UI_TEST).write_text(APPROVED + " {}\n")
        self.assert_rejected(self.swift("test"), UI_TEST, "Approved")
        (self.package / UI_TEST).write_text("")
        self.assert_rejected(self.swift("build"), CORE, "Approved")
