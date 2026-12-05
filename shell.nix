{ withEmulator ? false }:

let
  acceptLicenses = builtins.getEnv "NIXPKGS_ACCEPT_ANDROID_SDK_LICENSE" == "1";

  nixpkgs = fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/archive/2786a2a72088ecf32aea5b3ec52099e6a7cff78f.tar.gz";
    sha256 = "0fm3lxj743j3ksdhs31lb2sn9bkix3kvam2qb4hc8ipr2yzmbxbz";
  };
  pkgs = import nixpkgs {
    config = {
      allowUnfree = true;
      android_sdk.accept_license = acceptLicenses;
    };
  };

  buildTools = "37.0.0";
  android = pkgs.androidenv.composeAndroidPackages {
    platformVersions = [ "35" "36" "37.0" ];
    buildToolsVersions = [ "36.0.0" buildTools ];
    includeNDK = true;
    ndkVersions = [ "28.2.13676358" ];
    cmakeVersions = [ "3.22.1" ];
    includeEmulator = withEmulator;
    includeSystemImages = withEmulator;
    systemImageTypes = [ "google_apis" ];
    abiVersions = [ "x86_64" ];
    extraLicenses = pkgs.lib.optionals acceptLicenses [
      "android-googletv-license"
      "android-googlexr-license"
      "android-sdk-arm-dbt-license"
      "android-sdk-preview-license"
      "google-gdk-license"
      "intel-android-extra-license"
      "intel-android-sysimage-license"
      "microxr-sysimage-license"
      "mips-android-sysimage-license"
    ];
  };
  sdk = "${android.androidsdk}/libexec/android-sdk";
in
pkgs.mkShell {
  packages = [
    pkgs.flutter350
    pkgs.jdk17
    android.androidsdk
    pkgs.git
    pkgs.gh
    pkgs.python3
    pkgs.actionlint
    pkgs.uv
  ]
  ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
    pkgs.chromium
    pkgs.llvmPackages.clang
    pkgs.llvmPackages.llvm
  ];

  FLUTTER_ROOT = "${pkgs.flutter350}";
  ANDROID_HOME = sdk;
  ANDROID_SDK_ROOT = sdk;
  JAVA_HOME = pkgs.jdk17.home;
  CHROME_EXECUTABLE = pkgs.lib.optionalString pkgs.stdenv.hostPlatform.isLinux "${pkgs.chromium}/bin/chromium";
  GRADLE_OPTS = "-Dorg.gradle.project.android.aapt2FromMavenOverride=${sdk}/build-tools/${buildTools}/aapt2";
}
