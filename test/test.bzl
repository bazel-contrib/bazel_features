"""Provides a macro to do some loading-time test assertions."""

load("@bazel_skylib//rules:build_test.bzl", "build_test")
load("//:features.bzl", "bazel_features")
load("//private:parse.bzl", "parse_versions")
load("//private:util.bzl", "BAZEL_VERSION", "ge", "lt", "parse_incompatible_env")

def _assert_lt(a, b):
    pa, pb = parse_versions(a, b)
    if pa >= pb:
        fail("expected '{}' to be less than '{}', but was not the case".format(a, b))

def _assert_eq(a, b):
    pa, pb = parse_versions(a, b)
    if pa != pb:
        fail("expected '{}' to be equal to '{}', but was not the case".format(a, b))

def _assert_gt(a, b):
    pa, pb = parse_versions(a, b)
    if pa <= pb:
        fail("expected '{}' to be greater than '{}', but was not the case".format(a, b))

def _assert_incompatible_env(value, default, expected):
    actual = parse_incompatible_env("TEST_VAR", value, default)
    if actual != expected:
        fail("expected parse_incompatible_env('TEST_VAR', {}, {}) to be {}, got {}".format(repr(value), default, expected, actual))

def run_test(name):
    """Performs some loading-time assertions about bazel_features' APIs, and creates a fake test target.

    Args:
      name: the name of the fake test target."""

    # some basic version parsing/comparison tests
    _assert_lt("6.1.0", "7.0.0")
    _assert_lt("6.0.1", "6.1.0")
    _assert_lt("6.0.0", "6.0.1")
    _assert_eq("6.0.0rc3", "6.0.0")
    _assert_lt("6.0.0-pre.20241113.4", "6.0.0rc3")
    _assert_lt("6.0.0rc2", "6.0.0rc3")
    _assert_eq("6.0.0rc3", "6.0.0rc3")
    _assert_gt("6.0.0rc4", "6.0.0rc3")
    _assert_lt("6.0.0rc9", "6.0.0rc10")
    _assert_gt("6.0.0", "6.0.0rc3")
    _assert_gt("6.0.1rc1", "6.0.0rc3")
    _assert_lt("6.0.0rc3", "6.1.0rc1")
    _assert_lt("6.0.0-pre.20241105.2", "6.0.0-pre.20241113.4")
    _assert_lt("6.0.0 some build metadata", "6.1.0 some other build metadata")
    _assert_lt("6.0.0", "")
    _assert_lt("1.0.0-alpha", "1.0.0-alpha.1")
    _assert_lt("1.0.0-alpha.1", "1.0.0-alpha.beta")
    _assert_lt("1.0.0-alpha.beta", "1.0.0-beta")
    _assert_lt("1.0.0-beta", "1.0.0-beta.2")
    _assert_lt("1.0.0-beta.2", "1.0.0-beta.11")
    _assert_lt("1.0.0-beta.11", "1.0.0-rc.1")
    _assert_lt("1.0.0-rc.1", "1.0.0")
    _assert_lt("10.0.0-pre.20260524.1", "10.0.0-pre-db077161e43484e4cb0f2270374ee33d05f3690d")

    # parsing of environment variables toggling incompatible changes
    for default in (False, True):
        _assert_incompatible_env(None, default, default)
        _assert_incompatible_env("", default, default)
        for value in ("1", "true", "True"):
            _assert_incompatible_env(value, default, True)
        for value in ("0", "false", "False"):
            _assert_incompatible_env(value, default, False)

    # the toolchain type migrations are toggled together
    toolchain_types_in_rules = [
        bazel_features.cc._toolchain_type_in_rules_cc,
        bazel_features.java._toolchain_type_in_rules_java,
        bazel_features.rules._toolchain_type_in_rules_python,
    ]
    if toolchain_types_in_rules not in ([False, False, False], [True, True, True]):
        fail("expected the _toolchain_type_in_rules_* features to agree, got {}".format(toolchain_types_in_rules))

    # a smoke test on the actual current Bazel version
    if not ge("0.0.1"):
        fail("somehow the current Bazel version (parsed: '{}') is not >= 0.0.1".format(BAZEL_VERSION))

    if not bazel_features.globals.DefaultInfo == DefaultInfo:
        fail("bazel_features.globals.DefaultInfo != DefaultInfo")

    if lt("8.0.0") != (bazel_features.globals.ProtoInfo != None):
        fail("lt(\"8.0.0\") != (bazel_features.globals.ProtoInfo != None)")

    if not bazel_features.globals.__TestingOnly_NeverAvailable == None:
        fail("bazel_features.globals.__TestingOnly_NeverAvailable != None")

    if (lt("6.0.0-pre.20220630.1") or ge("9.0.0-pre.20250921.2")) and bazel_features.globals.CcSharedLibraryInfo != None:
        fail("bazel_features.globals.CcSharedLibraryInfo != None")
    elif (ge("6.0.0-pre.20220630.1") and lt("9.0.0-pre.20250921.2")) and bazel_features.globals.CcSharedLibraryInfo == None:
        fail("bazel_features.globals.CcSharedLibraryInfo == None")

    # the pseudo test target that doesn't actually test anything
    build_test(
        name = name,
        targets = ["BUILD.bazel"],
    )
