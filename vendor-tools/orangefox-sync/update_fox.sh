#!/bin/bash
# ***************************************************************************************
# - Sync updates to OrangeFox; manifest-managed checkouts use repo sync only
# - Legacy minimal manifests also update separately cloned OrangeFox projects
# - This is only for fox_12.1 or fox_14.1
# - Author:  DarthJabba9
# - Version: generic:014
# - Date:    10 December 2026
# ***************************************************************************************

# the version number of this script
SCRIPT_VERSION="20261210_v2";

# Our starting point (Fox base dir)
BASE_DIR="$PWD";

# manifest directory
MANIFEST_DIR="";

# default branch
FOX_BRANCH=fox_12.1;

# print a message and terminate with errorcode 1
abort() {
  echo "$@";
  exit 1;
}

# help
help_screen() {
  echo "Script to sync updates to the build system and OrangeFox sources";
  echo "Usage = $0 <arguments>";
  echo "Arguments:";
  echo "    -h, -H, --help 			print this help screen and quit";
  echo "    -d, -D, --debug 			debug mode: print each command being executed";
  echo "    -p, -P, --path <absolute_path>	root of the manifest checkout";
  echo "    -s, -S, --ssh <'0' or '1'>		set 'USE_SSH' for legacy project clones (12.1/14.1)";
  echo "";
  echo "Examples:";
  echo "    $0 --path ~/OrangeFox_14.1";
  echo "    $0 --path ~/OrangeFox_12.1";
  echo "    $0 --path ~/OrangeFox/fox_12.1 --debug";
  echo "";
  echo "- You must supply an *absolute* path for the '--path' switch";
  echo "";
  echo "- Do *NOT* use this script to update the fox_16.0 branch. Use 'repo sync' for that.";
  exit 0;
}

# process the command line arguments
Process_CMD_Line() {
    echo "$0, v$SCRIPT_VERSION";

   if [ -z "$1" ]; then
      help_screen;
   fi

   echo "- Script to sync updates to the build system and OrangeFox sources";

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
             # path
                -p | -P | --path)
                        shift;
                        [ -n "$1" ] && MANIFEST_DIR=$1;
                ;;
             # ssh
                -s | -S | --ssh)
                        shift;
                        [ "$1" = "0" -o "$1" = "1" ] && USE_SSH=$1 || USE_SSH=0;
                ;;
                *)
                        help_screen;
                ;;
        esac
     shift
   done

   [ -z "$MANIFEST_DIR" ] && help_screen;

   # check some crucial directories
   [ ! -d "$MANIFEST_DIR/bootable/" -o ! -d "$MANIFEST_DIR/build/" -o ! -d "$MANIFEST_DIR/external/"  ] && abort "- Invalid manifest directory: \"$MANIFEST_DIR\"";

   # verify that we have fox_12.1 or fox_14.1
   cd "$MANIFEST_DIR/bootable/recovery/";
   export FOX_BRANCH=$(git branch --show-current);
   if [ "$FOX_BRANCH" = "fox_12.1" -o "$FOX_BRANCH" = "fox_14.1" ]; then
	echo "- Starting the script ...";
	echo "- The working directory is: \"$BASE_DIR\"";
	echo "- The manifest root directory is: \"$MANIFEST_DIR\"";
	echo "- The manifest branch is: \"$FOX_BRANCH\"";
   else
	abort "- Invalid OrangeFox branch: \"$FOX_BRANCH\"";
   fi
}

# use our own hosted system/update_engine
clone_system_update_engine() {
	cd $MANIFEST_DIR/;
	local sys_upd_engine="$MANIFEST_DIR/system/update_engine";
	local URL="https://gitlab.com/OrangeFox/system/update_engine.git";
	if [ "$USE_SSH" = "1" ]; then
		URL="git@gitlab.com:OrangeFox/system/update_engine.git";
	fi
	echo "-- Cloning the $FOX_BRANCH system/update_engine ...";

	rm -rf $sys_upd_engine;
	git clone $URL -b $FOX_BRANCH $sys_upd_engine;
	[ "$?" = "0" ] && echo "-- $FOX_BRANCH system/update_engine successfully updated." || echo "-- Error updating $FOX_BRANCH system/update_engine! Clone $URL manually!";
}

# use our own hosted system/vold
clone_system_vold() {
	cd $MANIFEST_DIR/;
	local sys_vold="$MANIFEST_DIR/system/vold";
	local URL="https://gitlab.com/OrangeFox/system/vold.git";
	if [ "$USE_SSH" = "1" ]; then
		URL="git@gitlab.com:OrangeFox/system/vold.git";
	fi
	echo "-- Cloning the $FOX_BRANCH system/vold ...";

	rm -rf $sys_vold;
	git clone $URL -b $FOX_BRANCH $sys_vold;
	[ "$?" = "0" ] && echo "-- $FOX_BRANCH system/vold successfully updated." || echo "-- Error updating $FOX_BRANCH system/vold! Clone $URL manually!";
}

# get our own hosted external/zstd (fox_12.1/fox_14.1 only)
clone_external_zstd() {
	local zstd_dir="$MANIFEST_DIR/external/zstd";
	cd $zstd_dir;
	local branch=$(git branch --show-current);
	if [ "$branch" = "fox_12.1" -o "$branch" = "fox_14.1" ]; then
		echo "- Updating the managed $branch external/zstd ...";
		git pull;
	elif [ -z "$branch" -o "$branch" = "twrp-12.1" -o "$branch" = "android-12.1" -o "$branch" = "twrp-14" -o "$branch" = "android-14" -o "$branch" = "android-14.1" ]; then
		local URL="https://gitlab.com/OrangeFox/external/zstd.git";
		if [ "$USE_SSH" = "1" ]; then
			URL="git@gitlab.com:OrangeFox/external/zstd.git";
		fi
		cd $MANIFEST_DIR/;

		echo "-- Cloning the $FOX_BRANCH external/zstd ...";
		rm -rf $zstd_dir;
		git clone $URL -b $FOX_BRANCH $zstd_dir;
		[ "$?" = "0" ] && echo "-- $FOX_BRANCH external/zstd successfully cloned." || echo "-- Error cloning $FOX_BRANCH external/zstd! Clone $URL manually!";
	fi
}

# Execute the update
DoUpdate() {
local recovery=$MANIFEST_DIR/bootable/recovery;
local vendor=$MANIFEST_DIR/vendor/recovery;
local se_omapi=$MANIFEST_DIR/external/se_omapi;
local update_engine=$MANIFEST_DIR/system/update_engine;
local sys_vold=$MANIFEST_DIR/system/vold;
local projects;

  cd "$MANIFEST_DIR" || abort "- Cannot enter manifest directory: \"$MANIFEST_DIR\"";
  projects=$(repo list --all --path-only) || abort "- Cannot read the effective manifest. Quitting.";
  # Complete manifests own both projects; legacy scripts clone the vendor separately.
  if grep -qx "bootable/recovery" <<< "$projects" && grep -qx "vendor/recovery" <<< "$projects"; then
     echo "- Updating all manifest-managed projects...";
     repo sync -c -j4 --no-clone-bundle --no-tags || abort "- Failed to sync the manifest-managed checkout. Quitting.";
     echo "- Finished.";
     cd "$BASE_DIR" || abort "- Cannot return to \"$BASE_DIR\"";
     exit 0;
  fi

  if [ ! -d "$recovery" ]; then
     abort "- Invalid recovery directory: \"$recovery\". Quitting.";
  elif [ ! -d "$vendor" ]; then
     abort "- Invalid vendor directory: \"$vendor\". Quitting.";
  elif [ ! -d "$update_engine" ]; then
     abort "- Invalid vendor directory: \"$update_engine\". Quitting.";
  elif [ ! -d "$sys_vold" ]; then
     abort "- Invalid vendor directory: \"$sys_vold\". Quitting.";
  fi
  
  # manifest
  echo "- Updating the build manifest...";
  echo "- You can ignore all errors relating to \"bootable/recovery\", or \"system/update_engine\", etc, etc ...";
  cd $MANIFEST_DIR && repo sync;
  
  # recovery sources
  echo "- Updating the recovery sources tree ...";
  cd $recovery && git pull;
  
  # vendor tree
  echo "- Updating the OrangeFox vendor tree ...";
  cd $vendor && git pull;

  # se_omapi
  if [ -d $se_omapi ]; then
	echo "- Updating se_omapi ...";
	cd $se_omapi && git pull;
  fi

  # update_engine
  cd $update_engine;
  local branch=$(git branch --show-current);
  if [ "$branch" = "fox_12.1" -o "$branch" = "fox_14.1" ]; then
	echo "- Updating the managed $branch system/update_engine ...";
	git pull;
  elif [ -z "$branch" -o "$branch" = "twrp-12.1" -o "$branch" = "android-12.1" -o "$branch" = "twrp-14" -o "$branch" = "android-14" -o "$branch" = "android-14.1" ]; then
		clone_system_update_engine;
  fi

  # vold
  cd $sys_vold;
  local branch=$(git branch --show-current);
  if [ "$branch" = "fox_12.1" -o "$branch" = "fox_14.1" ]; then
	echo "- Updating the managed $branch system/vold ...";
	git pull;
  elif [ -z "$branch" -o "$branch" = "twrp-12.1" -o "$branch" = "android-12.1" -o "$branch" = "twrp-14" -o "$branch" = "android-14" -o "$branch" = "android-14.1" ]; then
		clone_system_vold;
  fi

  # external/zstd
  if [ "$branch" = "fox_12.1" -o "$branch" = "fox_14.1"  ]; then
	clone_external_zstd;
  fi

  # finish
  echo "- Finished.";
  cd $BASE_DIR;
  exit 0;
}

# main()
Process_CMD_Line "$@";
DoUpdate;
#
