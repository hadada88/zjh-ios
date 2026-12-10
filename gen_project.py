#!/usr/bin/env python3
"""生成一个最小可用的 Xcode 工程 (project.pbxproj)，供 xcodebuild 直接编译。"""
import os

ROOT = os.path.dirname(os.path.abspath(__file__))

# 稳定 ID（24 位十六进制）
IDs = {
    "PROJECT": "A1000000000000000000001",
    "MAIN_GROUP": "A1000000000000000000002",
    "PRODUCTS_GROUP": "A1000000000000000000003",
    "APP_TARGET": "A1000000000000000000004",
    "PRODUCT_REF": "A1000000000000000000005",
    "PROJ_CONFIG_LIST": "A1000000000000000000006",
    "TARGET_CONFIG_LIST": "A1000000000000000000007",
    "PROJ_DEBUG": "A1000000000000000000008",
    "PROJ_RELEASE": "A1000000000000000000009",
    "TGT_DEBUG": "A100000000000000000000A",
    "TGT_RELEASE": "A100000000000000000000B",
    "SOURCES_BUILD": "A100000000000000000000C",
    "FRAMEWORKS_BUILD": "A100000000000000000000D",
    "RESOURCES_BUILD": "A100000000000000000000E",
    "INFO_PLIST_REF": "A100000000000000000000F",
}

# 源文件（相对 ZhaJinHuaApp/ 目录）
sources = [
    ("ZhaJinHuaAppApp.swift", "ZhaJinHuaAppApp.swift"),
    ("Models/Card.swift", "Card.swift"),
    ("Models/Deck.swift", "Deck.swift"),
    ("Models/GameEngine.swift", "GameEngine.swift"),
    ("Views/CardView.swift", "CardView.swift"),
    ("Views/GameView.swift", "GameView.swift"),
]

file_refs = []
build_files = []
for i, (path, name) in enumerate(sources):
    fid = f"A20000000000000000000{i:02X}"
    bid = f"A30000000000000000000{i:02X}"
    file_refs.append((fid, name, path))
    build_files.append((bid, fid))

def file_ref_block(fid, name, path):
    return f'''		{fid} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "{path}"; sourceTree = "<group>"; }};'''

def build_file_block(bid, fid):
    return f'''		{bid} /* {[n for f,n,p in file_refs if f==fid][0]} in Sources */ = {{isa = PBXBuildFile; fileRef = {fid} /* {[n for f,n,p in file_refs if f==fid][0]} */; }};'''

pbx = f'''// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{

/* Begin PBXBuildFile section */
{chr(10).join(build_file_block(b,f) for b,f in build_files)}
		{IDs["INFO_PLIST_REF"]} /* Info.plist in Resources */ = {{isa = PBXBuildFile; fileRef = {IDs["INFO_PLIST_REF"]} /* Info.plist */; }};
/* End PBXBuildFile section */

/* Begin PBXFileReference section */
{chr(10).join(file_ref_block(f,n,p) for f,n,p in file_refs)}
		{IDs["INFO_PLIST_REF"]} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};
		{IDs["PRODUCT_REF"]} /* ZhaJinHuaApp.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = ZhaJinHuaApp.app; sourceTree = BUILT_PRODUCTS_DIR; }};
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{IDs["FRAMEWORKS_BUILD"]} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{IDs["MAIN_GROUP"]} = {{
			isa = PBXGroup;
			children = (
				{IDs["PRODUCTS_GROUP"]} /* Products */,
				{chr(10).join(chr(9)*4 + f'{f} /* {n} */,' for f,n,p in file_refs)},
				{chr(9)*3}{IDs["INFO_PLIST_REF"]} /* Info.plist */,
			);
			sourceTree = "<group>";
		}};
		{IDs["PRODUCTS_GROUP"]} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{IDs["PRODUCT_REF"]} /* ZhaJinHuaApp.app */,
			);
			name = Products;
			sourceTree = "<group>";
		}};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{IDs["APP_TARGET"]} /* ZhaJinHuaApp */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {IDs["TARGET_CONFIG_LIST"]} /* Build configuration list for PBXNativeTarget "ZhaJinHuaApp" */;
			buildPhases = (
				{IDs["SOURCES_BUILD"]} /* Sources */,
				{IDs["FRAMEWORKS_BUILD"]} /* Frameworks */,
				{IDs["RESOURCES_BUILD"]} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = ZhaJinHuaApp;
			productName = ZhaJinHuaApp;
			productReference = {IDs["PRODUCT_REF"]} /* ZhaJinHuaApp.app */;
			productType = "com.apple.product-type.application";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{IDs["PROJECT"]} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastUpgradeCheck = 1500;
				TargetAttributes = {{
					{IDs["APP_TARGET"]} = {{
						CreatedOnToolsVersion = 15.0;
					}};
				}};
			}};
			buildConfigurationList = {IDs["PROJ_CONFIG_LIST"]} /* Build configuration list for PBXProject "ZhaJinHuaApp" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = zh_CN;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
				zh_CN,
			);
			mainGroup = {IDs["MAIN_GROUP"]};
			productRefGroup = {IDs["PRODUCTS_GROUP"]} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{IDs["APP_TARGET"]} /* ZhaJinHuaApp */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{IDs["RESOURCES_BUILD"]} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{IDs["INFO_PLIST_REF"]} /* Info.plist in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{IDs["SOURCES_BUILD"]} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{chr(10).join(chr(9)*4 + f'{b} /* {n} in Sources */,' for (b,f),(fid,n,p) in zip(build_files, file_refs))}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
		{IDs["PROJ_DEBUG"]} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				GCC_OPTIMIZATION_LEVEL = 0;
				IPHONEOS_DEPLOYMENT_TARGET = 14.0;
				SDKROOT = iphoneos;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
			}};
			name = Debug;
		}};
		{IDs["PROJ_RELEASE"]} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				ENABLE_NS_ASSERTIONS = NO;
				IPHONEOS_DEPLOYMENT_TARGET = 14.0;
				SDKROOT = iphoneos;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_OPTIMIZATION_LEVEL = "-O";
			}};
			name = Release;
		}};
		{IDs["TGT_DEBUG"]} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = "";
				CODE_SIGN_STYLE = Manual;
				CODE_SIGNING_ALLOWED = NO;
				CODE_SIGNING_REQUIRED = NO;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = ZhaJinHuaApp/Info.plist;
				INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.zjh.game;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Debug;
		}};
		{IDs["TGT_RELEASE"]} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = "";
				CODE_SIGN_STYLE = Manual;
				CODE_SIGNING_ALLOWED = NO;
				CODE_SIGNING_REQUIRED = NO;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = ZhaJinHuaApp/Info.plist;
				INFOPLIST_KEY_UIApplicationSceneManifest_Generation = YES;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.zjh.game;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Release;
		}};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{IDs["PROJ_CONFIG_LIST"]} /* Build configuration list for PBXProject "ZhaJinHuaApp" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{IDs["PROJ_DEBUG"]} /* Debug */,
				{IDs["PROJ_RELEASE"]} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{IDs["TARGET_CONFIG_LIST"]} /* Build configuration list for PBXNativeTarget "ZhaJinHuaApp" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{IDs["TGT_DEBUG"]} /* Debug */,
				{IDs["TGT_RELEASE"]} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */
	}};
	rootObject = {IDs["PROJECT"]} /* Project object */;
}}
'''

proj_dir = os.path.join(ROOT, "ZhaJinHuaApp.xcodeproj")
os.makedirs(proj_dir, exist_ok=True)
with open(os.path.join(proj_dir, "project.pbxproj"), "w", encoding="utf-8") as f:
    f.write(pbx)
print("生成:", os.path.join(proj_dir, "project.pbxproj"))
