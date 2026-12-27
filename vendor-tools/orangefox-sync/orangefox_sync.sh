#!/bin/bash
# ***************************************************************************************
# - Script to set up things for building OrangeFox
# - Android 16 uses the complete OrangeFox manifest without local patches or clones
# - Legacy branches patch a twrp minimal manifest and clone OrangeFox projects
# - Author:  DarthJabba9
# - Version: generic:038
# - Date:    10 December 2026
#
# 	* Changes for v007 (20220430)  - make it clear that fox_12.1 is not ready
# 	* Changes for v008 (20220708)  - fox_12.1 is now ready
# 	* Changes for v009 (20220708A) - try to cherry-pick the system vold stuff from gerrit
# 	* Changes for v010 (20220708B) - move the cherry-pick call
# 	* Changes for v011 (20220731)  - update the system vold patchset number to 10
# 	* Changes for v012 (20220806)  - update the system vold patchset number to 12
# 	* Changes for v013 (20220803)  - try to ensure that the submodules are updated
# 	* Changes for v014 (20220908)  - don't apply the system vold patch: it is no longer needed
# 	* Changes for v015 (20221206)  - remove support for manifests earlier than 11.0; only fox_11.0 and fox_12.1 are now officially supported
# 	* Changes for v016 (20230531)  - dispense with the submodules stuff
# 	* Changes for v017 (20250224)  - add fox_14.1 branch (this branch is *EXPERIMENTAL*)
# 	* Changes for v018 (20250321)  - Enter R11.2; the 11.0 manifest is no longer supported
# 	* Changes for v019 (20250514)  - Enter R11.3; add retry on 'git clone' failures
# 	* Changes for v020 (20250702)  - patch system/vold/ for aidl weaver support (fox_14.1)
# 	* Changes for v021 (20251104)  - patch .repo/manifests/remove-minimal.xml (fox_14.1); patch update_engine (fox_12.1)
# 	* Changes for v022 (20251106)  - add se_omapi to fox_14.1 branch (*EXPERIMENTAL*)
# 	* Changes for v023 (20251109)  - patch .repo/manifests/remove-minimal.xml (fox_14.1) to restore gflags (needed for snapuserd)
# 	* Changes for v024 (20260410)  - fix qcom-common branch issues
# 	* Changes for v025 (20260526)  - update base version to R12.0; try to work around fox_14.1 manifest patch issues;
# 	* Changes for v026 (20260527)  - optimise repo sync; optimise fox_14.1 patches
# 	* Changes for v027 (20260603)  - patch vendor/twrp to pull in an OrangeFox makefile
# 	* Changes for v028 (20260814)  - patch fox_14.1 update_engine to allow allocatable space to be overridden
# 	* Changes for v029 (20260913)  - use the new unified ('main') branch of the vendor tree
# 	* Changes for v030 (20260922)  - sync fox_16.0 directly from the complete OrangeFox manifest
#	* Changes for v031 (20260928)  - Make 'TW_NO_HAPTICS' generally visible (fox_12.1 and fox_14.1)
#	* Changes for v032 (20261014)  - Refactor parts of the script; consolidate the system patches (remove separate diffs for vold, update_engine, etc)
#	* Changes for v033 (20261107)  - Edit fox_12.1/fox_14.1 make files to process 'BOARD_RECOVERY_IMAGE_PREPARE' before calculating checksums
#	* Changes for v034 (20261124)  - Clone the managed fox_14.1 system/update_engine from the OrangeFox gitlab repository, for zstd support
#	* Changes for v035 (20261202)  - Clone the managed fox_12.1 system/update_engine from the OrangeFox gitlab repository, for zstd support
#	* Changes for v036 (20261205)  - Clone the managed fox_12.1 external/zstd from the OrangeFox gitlab repository, for inline building
#	* Changes for v037 (20261210)  - Clone the managed fox_14.1 external/zstd from the OrangeFox gitlab repository, for inline building
#	* Changes for v038 (20261210_v2)- Clone the managed fox_12.1/fox_14.1 system/vold from the OrangeFox gitlab repository
#
# ***************************************************************************************

# the version number of this script
SCRIPT_VERSION="20261210_v2";

# the base version of the current OrangeFox
FOX_BASE_VERSION="R12.0";

# Our starting point (Fox base dir)
BASE_DIR="$PWD";

# default directory for the new manifest
MANIFEST_DIR="";

# the twrp minimal manifest
MIN_MANIFEST="https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git";

# functions to set up things for each supported manifest branch
do_fox_160() {
	BASE_VER=16;
	FOX_BRANCH="fox_16.0";
	FOX_DEF_BRANCH="fox_16.0";
	[ -z "$MANIFEST_DIR" ] && MANIFEST_DIR="$BASE_DIR/$FOX_DEF_BRANCH";
}

do_fox_141() {
	MIN_MANIFEST="https://github.com/nebrassy/platform_manifest_twrp_aosp.git";
	BASE_VER=14;
	FOX_BRANCH="fox_14.1";
	FOX_DEF_BRANCH="fox_14.1";
	TWRP_BRANCH="twrp-14";
	DEVICE_BRANCH="android-14";
	TW_DEVICE_BRANCH="android-14.1";
	test_build_device="peridot_new"; # the device whose tree we can clone for compiling a test build
	[ -z "$MANIFEST_DIR" ] && MANIFEST_DIR="$BASE_DIR/$FOX_DEF_BRANCH";
}

do_fox_121() {
	BASE_VER=12;
	FOX_BRANCH="fox_12.1";
	FOX_DEF_BRANCH="fox_12.1";
	TWRP_BRANCH="twrp-12.1";
	DEVICE_BRANCH="android-12.1";
	TW_DEVICE_BRANCH="android-12.1";
	test_build_device="miatoll"; # the device whose tree we can clone for compiling a test build
	[ -z "$MANIFEST_DIR" ] && MANIFEST_DIR="$BASE_DIR/$FOX_DEF_BRANCH";
}

# help
help_screen() {
  echo "Script to set up things for building OrangeFox";
  echo "Usage = $0 <arguments>";
  echo "Arguments:";
  echo "    -h, -H, --help 			print this help screen and quit";
  echo "    -d, -D, --debug 			debug mode: print each command being executed";
  echo "    -s, -S, --ssh <'0' or '1'>		set 'USE_SSH' for legacy project clones (12.1/14.1 only)";
  echo "    -p, -P, --path <absolute_path>	sync the manifest into the directory '<absolute_path>'";
  echo "    -b, -B, --branch <branch>		get the manifest for '<branch>'";
  echo "    	'<branch>' must be one of the following branches:";
  echo "    		16.0 (complete no-WLAN OrangeFox manifest, including Mondrian)";
  echo "    		14.1";
  echo "    		12.1";
  echo "Examples:";
  echo "    $0 --branch 16.0 --path ~/OrangeFox_16.0";
  echo "    $0 --branch 14.1 --path ~/OrangeFox_14.1";
  echo "    $0 --branch 14.1 --path ~/OrangeFox/14.1 --debug";
  echo "    $0 --branch 12.1 --path ~/OrangeFox_12.1";
  echo "    $0 --branch 12.1 --path ~/OrangeFox/12.1 --ssh 1";
  echo "";
  echo "- You *MUST* supply an *ABSOLUTE* path for the '--path' switch";
  echo "";
  exit 0;
}

#######################################################################
# test the command line arguments
Process_CMD_Line() {
   if [ -z "$1" ]; then
      help_screen;
   fi

   while (( "$#" )); do

        case "$1" in
            # debug mode - show some verbose outputs
                -d | -D | --debug)
                        set -o xtrace;
                ;;
             # help
                -h | -H | --help)
                        help_screen;
                ;;
             # ssh
                -s | -S | --ssh)
                        shift;
                        [ "$1" = "0" -o "$1" = "1" ] && USE_SSH=$1 || USE_SSH=0;
                ;;
             # path
                -p | -P | --path)
                        shift;
                        [ -n "$1" ] && MANIFEST_DIR=$1;
                ;;
             # branch
                -b | -B | --branch)
                	shift;
			if [ "$1" = "16.0" ]; then
				do_fox_160;
			elif [ "$1" = "14.1" ]; then
				echo "**************";
				echo "*** Syncing will take a *VERY* long time";
				echo "**************";
				do_fox_141;
			elif [ "$1" = "12.1" ]; then
				do_fox_121;
			else
				echo "Invalid branch \"$1\". Read the help screen below.";
				echo "";
				help_screen;
			fi
		;;

	esac
      shift
   done

   # do we have all the necessary branch information?
   if [ -z "$FOX_BRANCH" -o -z "$FOX_DEF_BRANCH" ] || { [ "$BASE_VER" != "16" ] && [ -z "$TWRP_BRANCH" -o -z "$DEVICE_BRANCH" ]; }; then
   	echo "No branch has been specified. Read the help screen below.";
   	echo "";
   	help_screen;
   fi

  # do we have a manifest directory?
  if [ -z "$MANIFEST_DIR" ]; then
   	echo "No path has been specified for the manifest. Read the help screen below.";
   	echo "";
   	help_screen;
  fi
}
#######################################################################

# print message and quit
abort() {
  echo "$@";
  exit 1;
}

# update the environment after processing the command line
update_environment() {
  # where to log the location of the manifest directory upon successful sync and patch
  SYNC_LOG="$BASE_DIR"/"$FOX_DEF_BRANCH"_"manifest.sav";

  # by default, don't use SSH for the "git clone" commands; to use SSH, you can also export USE_SSH=1 before starting
  [ -z "$USE_SSH" ] && USE_SSH="0";

  # the "diff" file(s) that will be used to patch the original manifest
  PATCH_FILE="$BASE_DIR/patches/patch-manifest-$FOX_DEF_BRANCH.diff";
  PATCH_REMOVE_MINIMAL="$BASE_DIR/patches/patch-remove-minimal-$FOX_DEF_BRANCH.diff";
  PATCH_VENDOR_TWRP="$BASE_DIR/patches/patch-vendor-twrp-$FOX_DEF_BRANCH.diff";
  PATCH_SYSTEM_REPOS="$BASE_DIR/patches/patch-system-$FOX_DEF_BRANCH.diff";

  # the directory in which the patch of the manifest will be executed
  MANIFEST_BUILD_DIR="$MANIFEST_DIR/build";

  # other possibly relevant patch directories
  MANIFEST_SYSTEM_DIR="$MANIFEST_DIR/system";
  MANIFEST_REPO_MANIFESTS_DIR="$MANIFEST_DIR/.repo/manifests";
  MANIFEST_VENDOR_TWRP_DIR="$MANIFEST_DIR/vendor/twrp";
}

# init the script, ensure we have the patch file, and create the manifest directory
init_script() {
  echo "-- Starting the script ...";
  [ ! -f "$PATCH_FILE" ] && abort "-- I cannot find the patch file: $PATCH_FILE - quitting!";

  echo "-- The new build system will be located in \"$MANIFEST_DIR\"";
  mkdir -p $MANIFEST_DIR;
  [ "$?" != "0" -a ! -d $MANIFEST_DIR ] && {
    abort "-- Invalid directory: \"$MANIFEST_DIR\". Quitting.";
  }
}

# try to optimise syncing
repo_sync() {
	repo sync --force-sync -c -j4 --no-clone-bundle --no-tags "$@";
#	repo sync --force-sync -c -j$(nproc --all) --no-clone-bundle --no-tags "$@";
}

# repo init and repo sync
get_twrp_minimal_manifest() {
  cd $MANIFEST_DIR;
  echo "-- Initialising the $TWRP_BRANCH minimal manifest repo ...";
  repo init --depth=1 -u $MIN_MANIFEST -b $TWRP_BRANCH;
  [ "$?" != "0" ] && {
   abort "-- Failed to initialise the minimal manifest repo. Quitting.";
  }
  echo "-- Done.";

  echo "-- Syncing the $TWRP_BRANCH minimal manifest repo ...";
  repo_sync;
  [ "$?" != "0" ] && {
   abort "-- Failed to Sync the minimal manifest repo. Quitting.";
  }
  echo "-- Done.";
}

# patch vendor/twrp
patch_vendor_twrp() {
	echo "-- Patching the $TWRP_BRANCH vendor/twrp ...";
	cd $MANIFEST_VENDOR_TWRP_DIR/;
	patch -p1 < $PATCH_VENDOR_TWRP;
	[ "$?" = "0" ] && echo "-- The $TWRP_BRANCH vendor/twrp has been patched successfully" || echo "-- Error! Failed to patch the $TWRP_BRANCH vendor/twrp !";
}

# patch the system/ repositories
patch_system_repos() {
	echo "-- Patching the $TWRP_BRANCH system/ for building OrangeFox for native $DEVICE_BRANCH devices ...";
	cd $MANIFEST_SYSTEM_DIR;
	patch -p1 < $PATCH_SYSTEM_REPOS;
	[ "$?" = "0" ] && echo "-- The $TWRP_BRANCH system/ has been patched successfully" || echo "-- Error! Failed to patch the $TWRP_BRANCH system/ !";
}

# patch the build system for OrangeFox
patch_minimal_manifest() {
   echo "-- Patching the $TWRP_BRANCH minimal manifest for building OrangeFox for native $DEVICE_BRANCH devices ...";
   cd $MANIFEST_BUILD_DIR;
   patch -p1 < $PATCH_FILE;
   [ "$?" = "0" ] && echo "-- The $TWRP_BRANCH minimal manifest has been patched successfully" || abort "-- Failed to patch the $TWRP_BRANCH minimal manifest! Quitting.";

   # --- 14.1 branch
   if [ "$BASE_VER" = "14" -o "$FOX_BRANCH" = "fox_14.1" ]; then
      echo "-- Patching the $TWRP_BRANCH .repo/manifests for building OrangeFox for native $DEVICE_BRANCH devices ...";
      cd $MANIFEST_REPO_MANIFESTS_DIR;
      patch -p1 < $PATCH_REMOVE_MINIMAL;
      [ "$?" = "0" ] && echo "-- The $TWRP_BRANCH .repo/manifests has been patched successfully" || echo "-- Error! Failed to patch the $TWRP_BRANCH .repo/manifests !";

      # try to catch and work around any issues relating to patching remove-minimal.xml
      cd $MANIFEST_DIR/;
      local remote_branch="android14-qpr3-release";
      local remote_url="https://android.googlesource.com/platform";

      # external/ + hardware/google/
      local depends="external/guava external/gflags hardware/google/interfaces hardware/google/pixel";

      # first try resyncing
      repo_sync $depends;

      # backup check
      for i in $depends
      do
	if [ ! -d $i ]; then
		echo "** Workaround: cloning $i ...";
		git clone --depth=1 $remote_url/$i -b $remote_branch $i;
	fi
      done
   fi
   # --- end 14.1 branch

   # patch the system/ repos
   patch_system_repos;

   # patch vendor/twrp
   patch_vendor_twrp;

   # save location of manifest dir
   cd $MANIFEST_DIR/;
   echo "#" &> $SYNC_LOG;
   echo "MANIFEST_DIR=$MANIFEST_DIR" >> $SYNC_LOG;
   echo "#" >> $SYNC_LOG;
}

# get our own hosted system/update_engine
clone_system_update_engine() {
   if [ "$BASE_VER" = "14" -o "$FOX_BRANCH" = "fox_14.1" -o "$BASE_VER" = "12" -o "$FOX_BRANCH" = "fox_12.1" ]; then
	cd $MANIFEST_DIR/;
	local sys_upd_engine="$MANIFEST_DIR/system/update_engine";
	local URL="https://gitlab.com/OrangeFox/system/update_engine.git";
	if [ "$USE_SSH" = "1" ]; then
		URL="git@gitlab.com:OrangeFox/system/update_engine.git";
	fi
	echo "-- Cloning the $FOX_BRANCH system/update_engine ...";
	rm -rf $sys_upd_engine;
	git clone $URL -b $FOX_BRANCH $sys_upd_engine;
	[ "$?" = "0" ] && echo "-- $FOX_BRANCH system/update_engine successfully cloned." || echo "-- Error cloning $FOX_BRANCH system/update_engine! Clone $URL manually!";
   fi
}

# get our own hosted system/vold
clone_system_vold() {
   if [ "$BASE_VER" = "14" -o "$FOX_BRANCH" = "fox_14.1" -o "$BASE_VER" = "12" -o "$FOX_BRANCH" = "fox_12.1" ]; then
	cd $MANIFEST_DIR/;
	local sys_upd_vold="$MANIFEST_DIR/system/vold";
	local URL="https://gitlab.com/OrangeFox/system/vold.git";
	if [ "$USE_SSH" = "1" ]; then
		URL="git@gitlab.com:OrangeFox/system/vold.git";
	fi
	echo "-- Cloning the $FOX_BRANCH system/vold ...";
	rm -rf $sys_upd_vold;
	git clone $URL -b $FOX_BRANCH $sys_upd_vold;
	[ "$?" = "0" ] && echo "-- $FOX_BRANCH system/vold successfully cloned." || echo "-- Error cloning $FOX_BRANCH system/vold! Clone $URL manually!";
   fi
}

# get our own hosted external/zstd (fox_12.1/fox_14.1 only)
clone_external_zstd() {
   if [ "$BASE_VER" = "12" -o "$FOX_BRANCH" = "fox_12.1" -o "$BASE_VER" = "14" -o "$FOX_BRANCH" = "fox_14.1" ]; then
	cd $MANIFEST_DIR/;
	local zstd_dir="$MANIFEST_DIR/external/zstd";
	local URL="https://gitlab.com/OrangeFox/external/zstd.git";
	if [ "$USE_SSH" = "1" ]; then
		URL="git@gitlab.com:OrangeFox/external/zstd.git";
	fi
	echo "-- Cloning the $FOX_BRANCH external/zstd ...";
	rm -rf $zstd_dir;
	git clone $URL -b $FOX_BRANCH $zstd_dir;
	[ "$?" = "0" ] && echo "-- $FOX_BRANCH external/zstd successfully cloned." || echo "-- Error cloning $FOX_BRANCH external/zstd! Clone $URL manually!";
   fi
}

# get the qcom/twrp common stuff
clone_common() {
   cd $MANIFEST_DIR/;

   if [ ! -d "device/qcom/common" ]; then
   	echo "-- Cloning qcom common ...";
	git clone https://github.com/TeamWin/android_device_qcom_common -b $TW_DEVICE_BRANCH device/qcom/common;
	[ "$?" = "0" ] && echo "-- Qcom common has been cloned successfully" || echo "-- Failed to clone Qcom common! You will need to clone it manually.";
   fi

   if [ ! -d "device/qcom/twrp-common" ]; then
   	echo "-- Cloning twrp-common ...";
   	git clone https://github.com/TeamWin/android_device_qcom_twrp-common -b $DEVICE_BRANCH device/qcom/twrp-common;
	[ "$?" = "0" ] && echo "-- twrp-common has been cloned successfully" || echo "-- Failed to clone twrp-common! You will need to clone it manually.";
   fi
}

# get se_omapi (14.1 only)
clone_se_omapi() {
local dest="external/se_omapi";
local URL="";
   if [ "$USE_SSH" = "0" ]; then
      URL="https://gitlab.com/OrangeFox/external/se_omapi.git";
   else
      URL="git@gitlab.com:OrangeFox/external/se_omapi.git";
   fi

   if [ "$BASE_VER" = "14" -o "$FOX_BRANCH" = "fox_14.1" ]; then
	cd $MANIFEST_DIR/;

	# cleanup if we already have se_omapi there
	[ -d "$dest" ] && rm -rf "$dest";

	echo "-- Cloning se_omapi ...";
	git clone $URL -b $FOX_BRANCH "$dest";
	[ "$?" = "0" ] && echo "-- se_omapi has been cloned successfully" || echo "-- Error! Clone $URL manually to $dest";
   fi
}

# get the OrangeFox recovery sources
clone_fox_recovery() {
local URL="";
local BRANCH=$FOX_BRANCH;
   if [ "$USE_SSH" = "0" ]; then
      URL="https://gitlab.com/OrangeFox/bootable/Recovery.git";
   else
      URL="git@gitlab.com:OrangeFox/bootable/Recovery.git";
   fi

   mkdir -p $MANIFEST_DIR/bootable;
   [ ! -d $MANIFEST_DIR/bootable ] && {
      echo "-- Invalid directory: $MANIFEST_DIR/bootable";
      return;
   }

   cd $MANIFEST_DIR/bootable/;
   [ -d recovery/ ] && {
      echo  "-- Moving the TWRP recovery sources to /tmp";
      rm -rf /tmp/recovery;
      mv recovery /tmp;
   }

   echo "-- Pulling the OrangeFox recovery sources ...";
   git clone $URL -b $BRANCH recovery;
   [ "$?" = "0" ] && echo "-- The OrangeFox sources have been cloned successfully" || {
   	echo "-- Pulling the OrangeFox recovery sources (2nd attempt) ...";
   	sleep 1;
   	rm -rf recovery;
   	sleep 1;
   	git clone $URL -b $BRANCH recovery;
   	[ "$?" = "0" ] && echo "-- The OrangeFox sources have been cloned successfully" || abort "-- Failed to clone the OrangeFox sources! You will need to clone them manually.";
   }

   # cleanup /tmp/recovery/
   echo  "-- Cleaning up the TWRP recovery sources from /tmp";
   rm -rf /tmp/recovery;

   # create the directory for Xiaomi device trees
   mkdir -p $MANIFEST_DIR/device/xiaomi;
}

# get the OrangeFox vendor
clone_fox_vendor() {
local URL="";
local BRANCH="main";
   if [ "$USE_SSH" = "0" ]; then
      URL="https://gitlab.com/OrangeFox/vendor/recovery.git";
   else
      URL="git@gitlab.com:OrangeFox/vendor/recovery.git";
   fi

   echo "-- Preparing for cloning the OrangeFox vendor tree ...";
   rm -rf $MANIFEST_DIR/vendor/recovery;
   mkdir -p $MANIFEST_DIR/vendor;
   [ ! -d $MANIFEST_DIR/vendor ] && {
      echo "-- Invalid directory: $MANIFEST_DIR/vendor";
      return;
   }

   cd $MANIFEST_DIR/vendor;
   echo "-- Pulling the OrangeFox vendor tree ...";
   git clone $URL -b $BRANCH recovery;
   [ "$?" = "0" ] && echo "-- The OrangeFox vendor tree has been cloned successfully" || {
   	echo "-- Pulling the OrangeFox vendor tree (2nd attempt) ...";
   	sleep 1;
   	rm -rf recovery;
   	sleep 1;
   	git clone $URL -b $BRANCH recovery;
   	[ "$?" = "0" ] && echo "-- The OrangeFox vendor tree has been cloned successfully" || abort "-- Failed to clone the OrangeFox vendor tree! You will need to clone it manually.";
   }
}

# get device trees
get_device_tree() {
local DIR=$MANIFEST_DIR/device/xiaomi;
   mkdir -p $DIR;
   cd $DIR;
   [ "$?" != "0" ] && {
      abort "-- get_device_tree() - Invalid directory: $DIR";
   }

   # test device
   local URL=git@gitlab.com:OrangeFox/device/"$test_build_device".git;
   [ "$USE_SSH" = "0" ] && URL=https://gitlab.com/OrangeFox/device/"$test_build_device".git;
   echo "-- Pulling the $test_build_device device tree ...";
   git clone $URL -b "$FOX_DEF_BRANCH" "$test_build_device";

   # done
   if [ -d "$test_build_device" -a -d "$test_build_device/recovery" ]; then
      echo "-- Finished fetching the OrangeFox $test_build_device device tree.";
   else
      abort "-- get_device_tree() - could not fetch the OrangeFox $test_build_device device tree.";
   fi
}

# test build
test_build() {
   # clone the device tree
   get_device_tree;

   # proceed with the test build
   export LC_ALL="C";
   export FOX_BUILD_TYPE="Alpha";
   export ALLOW_MISSING_DEPENDENCIES=true;
   export FOX_BUILD_DEVICE="$test_build_device";
   export OUT_DIR=$BASE_DIR/BUILDS/"$test_build_device";

   cd $BASE_DIR/;
   mkdir -p $OUT_DIR;

   cd $MANIFEST_DIR/;
   echo "-- Compiling a test build for device \"$test_build_device\". This will take a *VERY* long time ...";
   echo "-- Start compiling: ";

   . build/envsetup.sh;
   lunch twrp_"$test_build_device"-eng;

   # build for the device
   # are we building for a virtual A/B (VAB) device? (default is "no")
   local FOX_VAB_DEVICE=0;
   if [ "$FOX_VAB_DEVICE" = "1" ]; then
   	mka adbd bootimage;
   else
   	mka adbd recoveryimage;
   fi

   # any results?
   ls -all $(find "$OUT_DIR" -name "OrangeFox-*");
}

# do all the work!
WorkNow() {
    echo "$0, v$SCRIPT_VERSION";

    local START=$(date);

    Process_CMD_Line "$@";

    if [ "$BASE_VER" = "16" ]; then
        mkdir -p "$MANIFEST_DIR" || abort "-- Cannot create manifest directory: $MANIFEST_DIR";
        cd "$MANIFEST_DIR" || abort "-- Cannot enter manifest directory: $MANIFEST_DIR";
        echo "-- Initialising the complete fox_16.0 OrangeFox manifest ...";
        repo init --depth=1 -u https://gitlab.com/OrangeFox/Manifest.git -b fox_16.0 ||
            abort "-- Failed to initialise the OrangeFox manifest. Quitting.";
        echo "-- Syncing all manifest-managed projects ...";
        repo sync -c -j4 --no-clone-bundle --no-tags ||
            abort "-- Failed to sync the OrangeFox manifest. Quitting.";
        echo "-- Finished. Recovery, vendor, dependencies and device/xiaomi/mondrian are managed by repo.";
        exit 0;
    fi

    update_environment;

    init_script;

    get_twrp_minimal_manifest;

    patch_minimal_manifest;

    clone_system_update_engine;

    clone_system_vold;

    clone_external_zstd;

    clone_common;

    clone_se_omapi;

    clone_fox_recovery;

    clone_fox_vendor;

    # test_build; # comment this out - don't do a test build by default

    local STOP=$(date);
    echo "-- Stop time =$STOP";
    echo "-- Start time=$START";
    echo "-- Now, clone your device trees to the correct locations!";
    exit 0;
}

# --- main() ---
WorkNow "$@";
# --- end main() ---
