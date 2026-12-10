#!/usr/bin/env python3
"""生成一个最小可用的 Xcode 工程 (project.pbxproj)，供 xcodebuild 直接编译。"""
import os

ROOT = os.path.dirname(os.path.abspath(__file__))

# 稳定 ID（24 位十六进制），全部唯一
P = "A1000000000000000000"   # 项目级对象前缀
F = "A2000000000000000000"   # 文件引用前缀
B = "A3000000000000000000"   # 构建文件前缀

def pid(n): return f"{P}{n:04X}"
def fid(n): return f"{F}{n:04X}"
def bid(n): return f"{B}{n:04X}"

ID = {
    "PROJECT": pid(1), "MAIN_GROUP": pid(2), "PRODUCTS_GROUP": pid(3),
    "APP_TARGET": pid(4), "PRODUCT_REF": pid(5), "PROJ_CFG_LIST": pid(6),
    "TGT_CFG_LIST": pid(7), "PROJ_DEBUG": pid(8), "PROJ_RELEASE": pid(9),
    "TGT_DEBUG": pid(10), "TGT_RELEASE": pid(11), "SOURCES_BUILD": pid(12),
    "FRAMEWORKS_BUILD": pid(13), "RESOURCES_BUILD": pid(14), "PLIST_REF": pid(15),
    "PLIST_BUILD": pid(16), "ASSET_REF": pid(17), "ASSET_BUILD": pid(18),
}

# 源文件：显示名、相对路径
sources = [
    ("ZhaJinHuaAppApp.swift", "ZhaJinHuaAppApp.swift"),
    ("CrashGuard.swift", "CrashGuard.swift"),
    ("Card.swift", "Models/Card.swift"),
    ("Deck.swift", "Models/Deck.swift"),
    ("GameEngine.swift", "Models/GameEngine.swift"),
    ("CardView.swift", "Views/CardView.swift"),
    ("GameView.swift", "Views/GameView.swift"),
    ("Net.swift", "Net/Net.swift"),
    ("OnlineView.swift", "Views/OnlineView.swift"),
    ("OnlineRoomView.swift", "Views/OnlineRoomView.swift"),
]

TAB4 = "\t\t\t\t"
def lines_join(items, indent="\t\t"):
    return "\n".join(indent + x for x in items)

# 构建文件 section
build_file_lines = []
for i, (name, _) in enumerate(sources):
    build_file_lines.append(
        f"{bid(i)} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {fid(i)} /* {name} */; }};"
    )
# Info.plist 只由 INFOPLIST_FILE 构建设置处理，不加入 Resources phase，避免重复产出
# App 图标：通过 Assets.xcassets 资源目录参与编译
build_file_lines.append(
    f'{ID["ASSET_BUILD"]} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {ID["ASSET_REF"]} /* Assets.xcassets */; }};'
)

# 文件引用 section
fileref_lines = []
for i, (name, path) in enumerate(sources):
    fileref_lines.append(
        f'{fid(i)} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = "{path}"; sourceTree = "<group>"; }};'
    )
fileref_lines.append(
    f'{ID["PLIST_REF"]} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};'
)
fileref_lines.append(
    f'{ID["PRODUCT_REF"]} /* ZhaJinHuaApp.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = ZhaJinHuaApp.app; sourceTree = BUILT_PRODUCTS_DIR; }};'
)
fileref_lines.append(
    f'{ID["ASSET_REF"]} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; }};'
)

# main group children
main_children = [f'{ID["PRODUCTS_GROUP"]} /* Products */,']
for i, (name, _) in enumerate(sources):
    main_children.append(f'{fid(i)} /* {name} */,')
main_children.append(f'{ID["PLIST_REF"]} /* Info.plist */,')
main_children.append(f'{ID["ASSET_REF"]} /* Assets.xcassets */,')

# sources build phase files
src_phase = []
for i, (name, _) in enumerate(sources):
    src_phase.append(f'{bid(i)} /* {name} in Sources */,')

pbx = f'''// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{

/* Begin PBXBuildFile section */
{lines_join(build_file_lines)}
/* End PBXBuildFile section */

/* Begin PBXFileReference section */
{lines_join(fileref_lines)}
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{ID["FRAMEWORKS_BUILD"]} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{ID["MAIN_GROUP"]} = {{
			isa = PBXGroup;
			children = (
{lines_join(main_children, TAB4)}
			);
			path = ZhaJinHuaApp;
			sourceTree = "<group>";
		}};
		{ID["PRODUCTS_GROUP"]} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{ID["PRODUCT_REF"]} /* ZhaJinHuaApp.app */,
			);
			name = Products;
			sourceTree = "<group>";
		}};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{ID["APP_TARGET"]} /* ZhaJinHuaApp */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {ID["TGT_CFG_LIST"]} /* Build configuration list for PBXNativeTarget "ZhaJinHuaApp" */;
			buildPhases = (
				{ID["SOURCES_BUILD"]} /* Sources */,
				{ID["FRAMEWORKS_BUILD"]} /* Frameworks */,
				{ID["RESOURCES_BUILD"]} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = ZhaJinHuaApp;
			productName = ZhaJinHuaApp;
			productReference = {ID["PRODUCT_REF"]} /* ZhaJinHuaApp.app */;
			productType = "com.apple.product-type.application";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{ID["PROJECT"]} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastUpgradeCheck = 2600;
				TargetAttributes = {{
					{ID["APP_TARGET"]} = {{
						CreatedOnToolsVersion = 26.0;
					}};
				}};
			}};
			buildConfigurationList = {ID["PROJ_CFG_LIST"]} /* Build configuration list for PBXProject "ZhaJinHuaApp" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = {ID["MAIN_GROUP"]};
			productRefGroup = {ID["PRODUCTS_GROUP"]} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{ID["APP_TARGET"]} /* ZhaJinHuaApp */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{ID["RESOURCES_BUILD"]} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{ID["ASSET_BUILD"]} /* Assets.xcassets in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{ID["SOURCES_BUILD"]} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{lines_join(src_phase, TAB4)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
		{ID["PROJ_DEBUG"]} /* Debug */ = {{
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
		{ID["PROJ_RELEASE"]} /* Release */ = {{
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
		{ID["TGT_DEBUG"]} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGNING_ALLOWED = NO;
				CODE_SIGNING_REQUIRED = NO;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = ZhaJinHuaApp/Info.plist;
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
		{ID["TGT_RELEASE"]} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGNING_ALLOWED = NO;
				CODE_SIGNING_REQUIRED = NO;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = ZhaJinHuaApp/Info.plist;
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
		{ID["PROJ_CFG_LIST"]} /* Build configuration list for PBXProject "ZhaJinHuaApp" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{ID["PROJ_DEBUG"]} /* Debug */,
				{ID["PROJ_RELEASE"]} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{ID["TGT_CFG_LIST"]} /* Build configuration list for PBXNativeTarget "ZhaJinHuaApp" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{ID["TGT_DEBUG"]} /* Debug */,
				{ID["TGT_RELEASE"]} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */
	}};
	rootObject = {ID["PROJECT"]} /* Project object */;
}}
'''

proj_dir = os.path.join(ROOT, "ZhaJinHuaApp.xcodeproj")
os.makedirs(proj_dir, exist_ok=True)
with open(os.path.join(proj_dir, "project.pbxproj"), "w", encoding="utf-8") as f:
    f.write(pbx)
print("生成:", os.path.join(proj_dir, "project.pbxproj"))
