#!/usr/bin/env python3
"""
Plated Build & Verification Script

Fast, cross-platform Python script (Linux & Windows) for formatting,
analyzing, running tests, and generating release binaries for Plated.

Usage:
    python build.py [--codegen] [--clean] [--skip-tests] [--apk] [--appbundle]
"""

import argparse
import os
import shutil
import subprocess
import sys
import time

IS_WIN = sys.platform == "win32"

def print_step(title):
    print(f"\n==================================================")
    print(f"  {title}")
    print(f"==================================================")

def get_executable(name):
    """Find absolute executable path or fallback to command name."""
    exe = shutil.which(name)
    if exe:
        return exe
    if IS_WIN:
        exe_bat = shutil.which(f"{name}.bat") or shutil.which(f"{name}.cmd")
        if exe_bat:
            return exe_bat
    return name

def run_command(cmd, cwd=None):
    """Run a command cleanly on both Windows and Linux."""
    executable = get_executable(cmd[0])
    full_cmd = [executable] + cmd[1:]

    print(f"Executing: {' '.join(full_cmd)}")
    try:
        result = subprocess.run(
            full_cmd,
            cwd=cwd,
            shell=IS_WIN,
            check=True,
        )
        return result.returncode == 0
    except subprocess.CalledProcessError as e:
        print(f"\n[ERROR] Command failed with exit code {e.returncode}: {' '.join(cmd)}")
        return False
    except Exception as e:
        print(f"\n[ERROR] Unexpected error: {e}")
        return False

def main():
    parser = argparse.ArgumentParser(description="Plated cross-platform build script")
    parser.add_argument("--codegen", action="store_true", help="Run 'build_runner' code generation")
    parser.add_argument("--clean", action="store_true", help="Run 'flutter clean' before building")
    parser.add_argument("--skip-tests", action="store_true", help="Skip running flutter test")
    parser.add_argument("--apk", action="store_true", help="Build release APK (flutter build apk)")
    parser.add_argument("--appbundle", action="store_true", help="Build release App Bundle (flutter build appbundle)")
    args = parser.parse_args()

    project_root = os.path.dirname(os.path.abspath(__file__))
    os.chdir(project_root)

    start_time = time.time()

    # Step 1: Clean (Optional)
    if args.clean:
        print_step("Step 1: Flutter Clean")
        if not run_command(["flutter", "clean"]):
            sys.exit(1)

    # Step 2: Pub Get
    print_step("Step 2: Fetching Dependencies (flutter pub get)")
    if not run_command(["flutter", "pub", "get"]):
        sys.exit(1)

    # Step 3: Code Generation (Optional via --codegen)
    if args.codegen:
        print_step("Step 3: Running Code Generation (build_runner)")
        if not run_command(["dart", "run", "build_runner", "build", "--delete-conflicting-outputs"]):
            sys.exit(1)

    # Step 4: Formatting
    print_step("Step 4: Formatting Dart Code (dart format .)")
    if not run_command(["dart", "format", "."]):
        sys.exit(1)

    # Step 5: Static Analysis
    print_step("Step 5: Static Analysis (flutter analyze)")
    if not run_command(["flutter", "analyze"]):
        sys.exit(1)

    # Step 6: Tests
    if not args.skip_tests:
        print_step("Step 6: Running Tests (flutter test)")
        if not run_command(["flutter", "test"]):
            sys.exit(1)

    # Step 7: Release Binaries (Optional)
    if args.apk:
        print_step("Step 7: Building Release APK")
        if not run_command(["flutter", "build", "apk", "--release"]):
            sys.exit(1)

    if args.appbundle:
        print_step("Step 7: Building Release App Bundle (AAB)")
        if not run_command(["flutter", "build", "appbundle", "--release"]):
            sys.exit(1)

    elapsed = time.time() - start_time
    print_step(f"BUILD SUCCESSFUL in {elapsed:.1f}s!")

if __name__ == "__main__":
    main()
