#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <ServiceManagement/ServiceManagement.h>

static NSString * const MRHFavoritesDefaultsKey = @"FavoriteResolutionKeysByDisplay";
static NSString * const MRHAppcastURLString = @"https://github.com/mikerte/resoswitch/releases/latest/download/appcast.xml";

@interface ResolutionMode : NSObject
@property(nonatomic) CGDirectDisplayID displayID;
@property(nonatomic) CGDisplayModeRef mode;
@property(nonatomic) size_t width;
@property(nonatomic) size_t height;
@property(nonatomic) size_t pixelWidth;
@property(nonatomic) size_t pixelHeight;
@property(nonatomic) double refreshRate;
@property(nonatomic, copy) NSString *label;
@property(nonatomic, copy) NSString *favoriteKey;
@property(nonatomic) BOOL hiDPI;
@property(nonatomic) BOOL unusual;
@end

@implementation ResolutionMode

- (void)dealloc {
    if (_mode != NULL) {
        CGDisplayModeRelease(_mode);
    }
}

@end

@interface DisplayResolutionService : NSObject
- (NSArray<NSNumber *> *)activeDisplays;
- (NSString *)displayNameForID:(CGDirectDisplayID)displayID;
- (NSString *)stableKeyForDisplayID:(CGDirectDisplayID)displayID;
- (CGDisplayModeRef)copyCurrentModeForDisplayID:(CGDirectDisplayID)displayID;
- (ResolutionMode *)resolutionForDisplayID:(CGDirectDisplayID)displayID matchingDisplayMode:(CGDisplayModeRef)displayMode;
- (NSArray<ResolutionMode *> *)modesForDisplayID:(CGDirectDisplayID)displayID;
- (BOOL)mode:(ResolutionMode *)mode matchesCurrentMode:(CGDisplayModeRef)currentMode;
- (CGError)setMode:(ResolutionMode *)mode;
@end

@implementation DisplayResolutionService

- (NSArray<NSNumber *> *)activeDisplays {
    uint32_t count = 0;
    CGGetActiveDisplayList(0, NULL, &count);

    CGDirectDisplayID displays[count > 0 ? count : 1];
    CGError result = CGGetActiveDisplayList(count, displays, &count);
    if (result != kCGErrorSuccess || count == 0) {
        return @[ @(CGMainDisplayID()) ];
    }

    NSMutableArray<NSNumber *> *activeDisplays = [NSMutableArray arrayWithCapacity:count];
    for (uint32_t index = 0; index < count; index++) {
        if (CGDisplayIsOnline(displays[index])) {
            [activeDisplays addObject:@(displays[index])];
        }
    }

    return activeDisplays;
}

- (NSString *)displayNameForID:(CGDirectDisplayID)displayID {
    if (CGDisplayIsBuiltin(displayID)) {
        return @"Built-in Display";
    }

    for (NSScreen *screen in NSScreen.screens) {
        NSNumber *screenID = screen.deviceDescription[@"NSScreenNumber"];
        if (screenID.unsignedIntValue == displayID) {
            return screen.localizedName;
        }
    }

    return [NSString stringWithFormat:@"Display %u", displayID];
}

- (NSString *)stableKeyForDisplayID:(CGDirectDisplayID)displayID {
    uint32_t vendor = CGDisplayVendorNumber(displayID);
    uint32_t model = CGDisplayModelNumber(displayID);
    uint32_t serial = CGDisplaySerialNumber(displayID);

    if (vendor != 0 || model != 0 || serial != 0) {
        return [NSString stringWithFormat:@"vendor:%u-model:%u-serial:%u", vendor, model, serial];
    }

    return [NSString stringWithFormat:@"display:%u", displayID];
}

- (CGDisplayModeRef)copyCurrentModeForDisplayID:(CGDirectDisplayID)displayID {
    return CGDisplayCopyDisplayMode(displayID);
}

- (ResolutionMode *)resolutionForDisplayID:(CGDirectDisplayID)displayID matchingDisplayMode:(CGDisplayModeRef)displayMode {
    if (displayMode == NULL) {
        return nil;
    }

    for (ResolutionMode *mode in [self modesForDisplayID:displayID]) {
        if ([self mode:mode matchesCurrentMode:displayMode]) {
            return mode;
        }
    }

    ResolutionMode *fallback = [ResolutionMode new];
    fallback.displayID = displayID;
    fallback.mode = CGDisplayModeRetain(displayMode);
    fallback.width = CGDisplayModeGetWidth(displayMode);
    fallback.height = CGDisplayModeGetHeight(displayMode);
    fallback.pixelWidth = CGDisplayModeGetPixelWidth(displayMode);
    fallback.pixelHeight = CGDisplayModeGetPixelHeight(displayMode);
    fallback.refreshRate = CGDisplayModeGetRefreshRate(displayMode);
    fallback.hiDPI = fallback.pixelWidth != fallback.width || fallback.pixelHeight != fallback.height;
    fallback.favoriteKey = [self favoriteKeyForMode:fallback];
    fallback.label = [self labelForMode:fallback];
    fallback.unusual = [self isUnusualMode:fallback];
    return fallback;
}

- (NSArray<ResolutionMode *> *)modesForDisplayID:(CGDirectDisplayID)displayID {
    NSDictionary *options = @{ (__bridge NSString *)kCGDisplayShowDuplicateLowResolutionModes: @YES };
    CFArrayRef allModesRef = CGDisplayCopyAllDisplayModes(displayID, (__bridge CFDictionaryRef)options);
    if (allModesRef == NULL) {
        return @[];
    }

    NSArray *allModes = CFBridgingRelease(allModesRef);
    NSMutableArray<ResolutionMode *> *modes = [NSMutableArray arrayWithCapacity:allModes.count];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];

    for (id object in allModes) {
        CGDisplayModeRef displayMode = (__bridge CGDisplayModeRef)object;
        size_t width = CGDisplayModeGetWidth(displayMode);
        size_t height = CGDisplayModeGetHeight(displayMode);
        size_t pixelWidth = CGDisplayModeGetPixelWidth(displayMode);
        size_t pixelHeight = CGDisplayModeGetPixelHeight(displayMode);
        double refreshRate = CGDisplayModeGetRefreshRate(displayMode);

        if (width == 0 || height == 0) {
            continue;
        }

        ResolutionMode *mode = [ResolutionMode new];
        mode.displayID = displayID;
        mode.mode = CGDisplayModeRetain(displayMode);
        mode.width = width;
        mode.height = height;
        mode.pixelWidth = pixelWidth;
        mode.pixelHeight = pixelHeight;
        mode.refreshRate = refreshRate;
        mode.hiDPI = pixelWidth != width || pixelHeight != height;
        mode.favoriteKey = [self favoriteKeyForMode:mode];

        if ([seen containsObject:mode.favoriteKey]) {
            continue;
        }
        [seen addObject:mode.favoriteKey];

        mode.label = [self labelForMode:mode];
        mode.unusual = [self isUnusualMode:mode];
        [modes addObject:mode];
    }

    [modes sortUsingComparator:^NSComparisonResult(ResolutionMode *left, ResolutionMode *right) {
        NSUInteger leftArea = left.width * left.height;
        NSUInteger rightArea = right.width * right.height;

        if (leftArea > rightArea) return NSOrderedAscending;
        if (leftArea < rightArea) return NSOrderedDescending;
        if (left.width > right.width) return NSOrderedAscending;
        if (left.width < right.width) return NSOrderedDescending;
        if (left.height > right.height) return NSOrderedAscending;
        if (left.height < right.height) return NSOrderedDescending;
        if (left.hiDPI && !right.hiDPI) return NSOrderedAscending;
        if (!left.hiDPI && right.hiDPI) return NSOrderedDescending;
        if (left.refreshRate > right.refreshRate) return NSOrderedAscending;
        if (left.refreshRate < right.refreshRate) return NSOrderedDescending;
        return NSOrderedSame;
    }];

    return modes;
}

- (NSString *)favoriteKeyForMode:(ResolutionMode *)mode {
    return [NSString stringWithFormat:@"%zux%zu@%zux%zu@%.0f",
            mode.width,
            mode.height,
            mode.pixelWidth,
            mode.pixelHeight,
            mode.refreshRate];
}

- (NSString *)labelForMode:(ResolutionMode *)mode {
    NSMutableString *label = [NSMutableString stringWithFormat:@"%zu x %zu", mode.width, mode.height];

    if (mode.hiDPI) {
        [label appendString:@" HiDPI"];
    }

    if (mode.refreshRate > 0 && llround(mode.refreshRate) != 60) {
        [label appendFormat:@" @ %.0f Hz", mode.refreshRate];
    } else if (mode.refreshRate > 0) {
        [label appendString:@" @ 60 Hz"];
    }

    return label;
}

- (BOOL)isUnusualMode:(ResolutionMode *)mode {
    double scaleX = mode.width > 0 ? (double)mode.pixelWidth / (double)mode.width : 1.0;
    double scaleY = mode.height > 0 ? (double)mode.pixelHeight / (double)mode.height : 1.0;
    BOOL unusualScale = fabs(scaleX - scaleY) > 0.05 || (scaleX > 0 && fabs(scaleX - round(scaleX)) > 0.05);
    BOOL unusualRefresh = mode.refreshRate > 0 && mode.refreshRate < 50;
    BOOL tinyMode = mode.width < 1024 || mode.height < 640;
    BOOL veryLargeLogicalMode = mode.width >= 3000 || mode.height >= 2000;

    return unusualScale || unusualRefresh || tinyMode || veryLargeLogicalMode;
}

- (BOOL)mode:(ResolutionMode *)mode matchesCurrentMode:(CGDisplayModeRef)currentMode {
    if (currentMode == NULL) {
        return NO;
    }

    return CGDisplayModeGetWidth(currentMode) == mode.width
        && CGDisplayModeGetHeight(currentMode) == mode.height
        && CGDisplayModeGetPixelWidth(currentMode) == mode.pixelWidth
        && CGDisplayModeGetPixelHeight(currentMode) == mode.pixelHeight
        && llround(CGDisplayModeGetRefreshRate(currentMode)) == llround(mode.refreshRate);
}

- (CGError)setMode:(ResolutionMode *)mode {
    CGDisplayConfigRef config = NULL;
    CGError result = CGBeginDisplayConfiguration(&config);
    if (result != kCGErrorSuccess) {
        return result;
    }

    result = CGConfigureDisplayWithDisplayMode(config, mode.displayID, mode.mode, NULL);
    if (result != kCGErrorSuccess) {
        CGCancelDisplayConfiguration(config);
        return result;
    }

    return CGCompleteDisplayConfiguration(config, kCGConfigurePermanently);
}

@end

@interface FavoritesStore : NSObject
- (NSArray<NSString *> *)favoritesForDisplayKey:(NSString *)displayKey;
- (BOOL)isFavoriteMode:(ResolutionMode *)mode displayKey:(NSString *)displayKey;
- (void)addFavoriteMode:(ResolutionMode *)mode displayKey:(NSString *)displayKey;
- (void)removeFavoriteMode:(ResolutionMode *)mode displayKey:(NSString *)displayKey;
@end

@implementation FavoritesStore

- (NSMutableDictionary *)mutableFavorites {
    NSDictionary *stored = [NSUserDefaults.standardUserDefaults dictionaryForKey:MRHFavoritesDefaultsKey] ?: @{};
    NSMutableDictionary *copy = [NSMutableDictionary dictionaryWithCapacity:stored.count];

    for (NSString *key in stored) {
        NSArray *values = [stored[key] isKindOfClass:NSArray.class] ? stored[key] : @[];
        copy[key] = [values mutableCopy];
    }

    return copy;
}

- (NSArray<NSString *> *)favoritesForDisplayKey:(NSString *)displayKey {
    NSDictionary *stored = [NSUserDefaults.standardUserDefaults dictionaryForKey:MRHFavoritesDefaultsKey] ?: @{};
    NSArray *favorites = [stored[displayKey] isKindOfClass:NSArray.class] ? stored[displayKey] : @[];
    return favorites;
}

- (BOOL)isFavoriteMode:(ResolutionMode *)mode displayKey:(NSString *)displayKey {
    return [[self favoritesForDisplayKey:displayKey] containsObject:mode.favoriteKey];
}

- (void)addFavoriteMode:(ResolutionMode *)mode displayKey:(NSString *)displayKey {
    NSMutableDictionary *favorites = [self mutableFavorites];
    NSMutableArray *displayFavorites = [favorites[displayKey] mutableCopy] ?: [NSMutableArray array];

    if (![displayFavorites containsObject:mode.favoriteKey]) {
        [displayFavorites addObject:mode.favoriteKey];
    }

    favorites[displayKey] = displayFavorites;
    [NSUserDefaults.standardUserDefaults setObject:favorites forKey:MRHFavoritesDefaultsKey];
}

- (void)removeFavoriteMode:(ResolutionMode *)mode displayKey:(NSString *)displayKey {
    NSMutableDictionary *favorites = [self mutableFavorites];
    NSMutableArray *displayFavorites = [favorites[displayKey] mutableCopy] ?: [NSMutableArray array];
    [displayFavorites removeObject:mode.favoriteKey];
    favorites[displayKey] = displayFavorites;
    [NSUserDefaults.standardUserDefaults setObject:favorites forKey:MRHFavoritesDefaultsKey];
}

@end

@interface LoginItemService : NSObject
- (SMAppServiceStatus)status;
- (BOOL)toggleWithError:(NSError **)error;
- (void)openSettings;
@end

@implementation LoginItemService

- (SMAppServiceStatus)status {
    return SMAppService.mainAppService.status;
}

- (BOOL)toggleWithError:(NSError **)error {
    SMAppService *service = SMAppService.mainAppService;
    if (service.status == SMAppServiceStatusEnabled || service.status == SMAppServiceStatusRequiresApproval) {
        return [service unregisterAndReturnError:error];
    }

    return [service registerAndReturnError:error];
}

- (void)openSettings {
    [SMAppService openSystemSettingsLoginItems];
}

@end

@interface SafeSwitchController : NSObject
- (void)confirmMode:(ResolutionMode *)newMode
       previousMode:(ResolutionMode *)previousMode
           rollback:(void (^)(ResolutionMode *mode))rollback
               keep:(void (^)(void))keep;
@end

@implementation SafeSwitchController

- (void)confirmMode:(ResolutionMode *)newMode
       previousMode:(ResolutionMode *)previousMode
           rollback:(void (^)(ResolutionMode *mode))rollback
               keep:(void (^)(void))keep {
    NSAlert *alert = [NSAlert new];
    alert.alertStyle = NSAlertStyleWarning;
    alert.messageText = @"Keep this resolution?";
    alert.informativeText = [NSString stringWithFormat:@"Changed to %@. It will revert in 15 seconds unless you keep it.", newMode.label];
    [alert addButtonWithTitle:@"Keep"];
    [alert addButtonWithTitle:@"Revert"];

    __block BOOL finished = NO;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        if (!finished) {
            [NSApp stopModalWithCode:NSAlertSecondButtonReturn];
        }
    });

    NSInteger response = [alert runModal];
    finished = YES;

    if (response == NSAlertFirstButtonReturn) {
        if (keep) keep();
    } else if (previousMode != nil) {
        if (rollback) rollback(previousMode);
    }
}

@end

@interface UpdateController : NSObject
@property(nonatomic, strong) id sparkleUpdaterController;
- (BOOL)checkForUpdates;
@end

@implementation UpdateController

- (instancetype)init {
    self = [super init];
    if (self) {
        [self loadSparkleIfPresent];
    }
    return self;
}

- (void)loadSparkleIfPresent {
    NSURL *frameworkURL = [NSBundle.mainBundle.privateFrameworksURL URLByAppendingPathComponent:@"Sparkle.framework"];
    NSBundle *sparkleBundle = [NSBundle bundleWithURL:frameworkURL];
    if (sparkleBundle != nil && !sparkleBundle.loaded) {
        [sparkleBundle loadAndReturnError:nil];
    }
}

- (BOOL)checkForUpdates {
    Class controllerClass = NSClassFromString(@"SPUStandardUpdaterController");
    if (controllerClass != Nil) {
        if (self.sparkleUpdaterController == nil) {
            SEL initializer = NSSelectorFromString(@"initWithStartingUpdater:updaterDelegate:userDriverDelegate:");
            if ([controllerClass instancesRespondToSelector:initializer]) {
                NSMethodSignature *signature = [controllerClass instanceMethodSignatureForSelector:initializer];
                NSInvocation *invocation = [NSInvocation invocationWithMethodSignature:signature];
                id controller = [controllerClass alloc];
                BOOL startUpdater = YES;
                id nilDelegate = nil;

                invocation.target = controller;
                invocation.selector = initializer;
                [invocation setArgument:&startUpdater atIndex:2];
                [invocation setArgument:&nilDelegate atIndex:3];
                [invocation setArgument:&nilDelegate atIndex:4];
                [invocation invoke];
                __unsafe_unretained id initializedController = nil;
                [invocation getReturnValue:&initializedController];
                self.sparkleUpdaterController = initializedController;
            } else {
                self.sparkleUpdaterController = [[controllerClass alloc] init];
            }
        }

        SEL selector = NSSelectorFromString(@"checkForUpdates:");
        if ([self.sparkleUpdaterController respondsToSelector:selector]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
            [self.sparkleUpdaterController performSelector:selector withObject:nil];
#pragma clang diagnostic pop
            return YES;
        }
    }

    NSURL *url = [NSURL URLWithString:MRHAppcastURLString];
    NSAlert *alert = [NSAlert new];
    alert.alertStyle = NSAlertStyleInformational;
    alert.messageText = @"Updates are not connected yet";
    alert.informativeText = [NSString stringWithFormat:@"Sparkle is prepared for GitHub Releases, but the framework/appcast is not bundled yet.\n\nFuture appcast:\n%@", url.absoluteString];
    [alert runModal];
    return NO;
}

@end

@interface AppDelegate : NSObject <NSApplicationDelegate>
@property(nonatomic, strong) NSStatusItem *statusItem;
@property(nonatomic, strong) DisplayResolutionService *displayService;
@property(nonatomic, strong) FavoritesStore *favoritesStore;
@property(nonatomic, strong) LoginItemService *loginItemService;
@property(nonatomic, strong) SafeSwitchController *safeSwitchController;
@property(nonatomic, strong) UpdateController *updateController;
@end

@implementation AppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;

    [NSApp setActivationPolicy:NSApplicationActivationPolicyAccessory];

    self.displayService = [DisplayResolutionService new];
    self.favoritesStore = [FavoritesStore new];
    self.loginItemService = [LoginItemService new];
    self.safeSwitchController = [SafeSwitchController new];
    self.updateController = [UpdateController new];
    self.statusItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSSquareStatusItemLength];

    NSStatusBarButton *button = self.statusItem.button;
    button.image = [NSImage imageWithSystemSymbolName:@"display" accessibilityDescription:@"Display resolutions"];
    button.imagePosition = NSImageOnly;
    button.title = @"";

    [self rebuildMenu];
}

- (void)rebuildMenu {
    NSMenu *menu = [NSMenu new];
    menu.autoenablesItems = NO;

    NSArray<NSNumber *> *displays = [self.displayService activeDisplays];
    if (displays.count == 0) {
        NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:@"No displays found" action:nil keyEquivalent:@""];
        item.enabled = NO;
        [menu addItem:item];
    }

    for (NSUInteger index = 0; index < displays.count; index++) {
        CGDirectDisplayID displayID = displays[index].unsignedIntValue;
        if (index > 0) {
            [menu addItem:NSMenuItem.separatorItem];
        }

        [self addDisplaySectionForDisplayID:displayID toMenu:menu];
    }

    [menu addItem:NSMenuItem.separatorItem];
    [self addFooterItemsToMenu:menu];
    self.statusItem.menu = menu;
}

- (void)addDisplaySectionForDisplayID:(CGDirectDisplayID)displayID toMenu:(NSMenu *)menu {
    NSString *displayKey = [self.displayService stableKeyForDisplayID:displayID];
    CGDisplayModeRef currentMode = [self.displayService copyCurrentModeForDisplayID:displayID];
    ResolutionMode *currentResolution = [self.displayService resolutionForDisplayID:displayID matchingDisplayMode:currentMode];
    NSArray<ResolutionMode *> *modes = [self.displayService modesForDisplayID:displayID];

    NSString *currentTitle = currentResolution != nil
        ? [NSString stringWithFormat:@"Current: %@", currentResolution.label]
        : @"Current: Unknown";
    NSMenuItem *currentItem = [[NSMenuItem alloc] initWithTitle:currentTitle action:nil keyEquivalent:@""];
    currentItem.enabled = NO;
    [menu addItem:currentItem];

    NSMenuItem *displayTitle = [[NSMenuItem alloc] initWithTitle:[self.displayService displayNameForID:displayID]
                                                          action:nil
                                                   keyEquivalent:@""];
    displayTitle.enabled = NO;
    [menu addItem:displayTitle];

    NSArray<ResolutionMode *> *favoriteModes = [self favoriteModesForDisplayKey:displayKey fromModes:modes];
    if (favoriteModes.count > 0) {
        NSMenuItem *favoriteTitle = [[NSMenuItem alloc] initWithTitle:@"Favorites" action:nil keyEquivalent:@""];
        favoriteTitle.enabled = NO;
        [menu addItem:favoriteTitle];

        NSUInteger shortcutIndex = 1;
        for (ResolutionMode *mode in favoriteModes) {
            NSString *shortcut = shortcutIndex <= 9 ? [NSString stringWithFormat:@"%lu", (unsigned long)shortcutIndex] : @"";
            NSMenuItem *item = [self menuItemForMode:mode currentMode:currentMode displayKey:displayKey keyEquivalent:shortcut];
            item.keyEquivalentModifierMask = shortcut.length > 0 ? NSEventModifierFlagCommand : 0;
            [menu addItem:item];
            [menu addItem:[self favoriteMenuItemForMode:mode displayKey:displayKey]];
            shortcutIndex++;
        }

        [menu addItem:NSMenuItem.separatorItem];
    }

    if (modes.count == 0) {
        NSMenuItem *empty = [[NSMenuItem alloc] initWithTitle:@"No switchable resolutions found"
                                                       action:nil
                                                keyEquivalent:@""];
        empty.enabled = NO;
        [menu addItem:empty];
    }

    for (ResolutionMode *mode in modes) {
        [menu addItem:[self menuItemForMode:mode currentMode:currentMode displayKey:displayKey keyEquivalent:@""]];
        [menu addItem:[self favoriteMenuItemForMode:mode displayKey:displayKey]];
    }

    if (currentMode != NULL) {
        CGDisplayModeRelease(currentMode);
    }
}

- (NSArray<ResolutionMode *> *)favoriteModesForDisplayKey:(NSString *)displayKey fromModes:(NSArray<ResolutionMode *> *)modes {
    NSArray<NSString *> *favoriteKeys = [self.favoritesStore favoritesForDisplayKey:displayKey];
    NSMutableArray<ResolutionMode *> *favoriteModes = [NSMutableArray array];

    for (NSString *favoriteKey in favoriteKeys) {
        for (ResolutionMode *mode in modes) {
            if ([mode.favoriteKey isEqualToString:favoriteKey]) {
                [favoriteModes addObject:mode];
                break;
            }
        }
    }

    return favoriteModes;
}

- (NSMenuItem *)menuItemForMode:(ResolutionMode *)mode
                    currentMode:(CGDisplayModeRef)currentMode
                     displayKey:(NSString *)displayKey
                  keyEquivalent:(NSString *)keyEquivalent {
    BOOL favorite = [self.favoritesStore isFavoriteMode:mode displayKey:displayKey];
    NSString *prefix = favorite ? @"★ " : @"";
    NSString *suffix = mode.unusual ? @" ⚠" : @"";
    NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:[NSString stringWithFormat:@"%@%@%@", prefix, mode.label, suffix]
                                                  action:@selector(selectResolution:)
                                           keyEquivalent:keyEquivalent];
    item.target = self;
    item.representedObject = @{ @"mode": mode, @"displayKey": displayKey };
    item.state = [self.displayService mode:mode matchesCurrentMode:currentMode] ? NSControlStateValueOn : NSControlStateValueOff;
    return item;
}

- (NSMenuItem *)favoriteMenuItemForMode:(ResolutionMode *)mode displayKey:(NSString *)displayKey {
    BOOL favorite = [self.favoritesStore isFavoriteMode:mode displayKey:displayKey];
    NSString *favoriteActionTitle = favorite ? @"Remove Favorite" : @"Add Favorite";
    NSMenuItem *favoriteItem = [[NSMenuItem alloc] initWithTitle:[NSString stringWithFormat:@"%@ %@", favoriteActionTitle, mode.label]
                                                          action:@selector(toggleFavorite:)
                                                   keyEquivalent:@""];
    favoriteItem.target = self;
    favoriteItem.representedObject = @{ @"mode": mode, @"displayKey": displayKey };
    favoriteItem.alternate = YES;
    favoriteItem.keyEquivalentModifierMask = NSEventModifierFlagOption;
    return favoriteItem;
}

- (void)addFooterItemsToMenu:(NSMenu *)menu {
    NSMenuItem *optionsItem = [[NSMenuItem alloc] initWithTitle:@"Options" action:nil keyEquivalent:@""];
    optionsItem.submenu = [self optionsMenu];
    [menu addItem:optionsItem];

    NSMenuItem *refreshItem = [[NSMenuItem alloc] initWithTitle:@"Refresh" action:@selector(rebuildMenu) keyEquivalent:@"r"];
    refreshItem.target = self;
    [menu addItem:refreshItem];

    NSMenuItem *updatesItem = [[NSMenuItem alloc] initWithTitle:@"Check for Updates..." action:@selector(checkForUpdates:) keyEquivalent:@""];
    updatesItem.target = self;
    [menu addItem:updatesItem];

    NSMenuItem *aboutItem = [[NSMenuItem alloc] initWithTitle:@"About ResoSwitch" action:@selector(showAbout:) keyEquivalent:@""];
    aboutItem.target = self;
    [menu addItem:aboutItem];

    NSMenuItem *quitItem = [[NSMenuItem alloc] initWithTitle:@"Quit ResoSwitch"
                                                      action:@selector(terminate:)
                                               keyEquivalent:@"q"];
    quitItem.target = NSApp;
    [menu addItem:quitItem];
}

- (NSMenu *)optionsMenu {
    NSMenu *optionsMenu = [NSMenu new];
    optionsMenu.autoenablesItems = NO;

    SMAppServiceStatus status = [self.loginItemService status];
    NSMenuItem *launchAtLoginItem = [[NSMenuItem alloc] initWithTitle:@"Start at Login"
                                                               action:@selector(toggleLaunchAtLogin:)
                                                        keyEquivalent:@""];
    launchAtLoginItem.target = self;
    launchAtLoginItem.state = status == SMAppServiceStatusEnabled ? NSControlStateValueOn : NSControlStateValueOff;
    [optionsMenu addItem:launchAtLoginItem];

    if (status == SMAppServiceStatusRequiresApproval) {
        NSMenuItem *statusItem = [[NSMenuItem alloc] initWithTitle:@"Requires approval in System Settings"
                                                            action:nil
                                                     keyEquivalent:@""];
        statusItem.enabled = NO;
        [optionsMenu addItem:statusItem];

        NSMenuItem *approvalItem = [[NSMenuItem alloc] initWithTitle:@"Open Login Items Settings"
                                                              action:@selector(openLoginItemsSettings:)
                                                       keyEquivalent:@""];
        approvalItem.target = self;
        [optionsMenu addItem:approvalItem];
    }

    [optionsMenu addItem:NSMenuItem.separatorItem];

    NSMenuItem *manageFavoritesItem = [[NSMenuItem alloc] initWithTitle:@"Manage Favorites" action:nil keyEquivalent:@""];
    manageFavoritesItem.submenu = [self manageFavoritesMenu];
    [optionsMenu addItem:manageFavoritesItem];

    return optionsMenu;
}

- (NSMenu *)manageFavoritesMenu {
    NSMenu *menu = [NSMenu new];
    menu.autoenablesItems = NO;

    NSArray<NSNumber *> *displays = [self.displayService activeDisplays];
    if (displays.count == 0) {
        NSMenuItem *empty = [[NSMenuItem alloc] initWithTitle:@"No displays found" action:nil keyEquivalent:@""];
        empty.enabled = NO;
        [menu addItem:empty];
        return menu;
    }

    for (NSNumber *displayNumber in displays) {
        CGDirectDisplayID displayID = displayNumber.unsignedIntValue;
        NSString *displayKey = [self.displayService stableKeyForDisplayID:displayID];
        NSMenuItem *displayItem = [[NSMenuItem alloc] initWithTitle:[self.displayService displayNameForID:displayID]
                                                             action:nil
                                                      keyEquivalent:@""];
        NSMenu *displayMenu = [NSMenu new];

        for (ResolutionMode *mode in [self.displayService modesForDisplayID:displayID]) {
            NSMenuItem *modeItem = [[NSMenuItem alloc] initWithTitle:mode.label
                                                              action:@selector(toggleFavorite:)
                                                       keyEquivalent:@""];
            modeItem.target = self;
            modeItem.representedObject = @{ @"mode": mode, @"displayKey": displayKey };
            modeItem.state = [self.favoritesStore isFavoriteMode:mode displayKey:displayKey] ? NSControlStateValueOn : NSControlStateValueOff;
            [displayMenu addItem:modeItem];
        }

        if (displayMenu.numberOfItems == 0) {
            NSMenuItem *empty = [[NSMenuItem alloc] initWithTitle:@"No resolutions found" action:nil keyEquivalent:@""];
            empty.enabled = NO;
            [displayMenu addItem:empty];
        }

        displayItem.submenu = displayMenu;
        [menu addItem:displayItem];
    }

    return menu;
}

- (void)selectResolution:(NSMenuItem *)sender {
    NSDictionary *payload = sender.representedObject;
    ResolutionMode *mode = payload[@"mode"];
    if (![mode isKindOfClass:ResolutionMode.class]) {
        return;
    }

    CGDisplayModeRef currentMode = [self.displayService copyCurrentModeForDisplayID:mode.displayID];
    ResolutionMode *previousMode = [self.displayService resolutionForDisplayID:mode.displayID matchingDisplayMode:currentMode];
    if (currentMode != NULL) {
        CGDisplayModeRelease(currentMode);
    }

    CGError result = [self.displayService setMode:mode];
    if (result != kCGErrorSuccess) {
        [self showErrorWithTitle:@"Resolution change failed"
                         message:[NSString stringWithFormat:@"Could not switch to %@. CoreGraphics returned %d.", mode.label, result]];
        return;
    }

    if (mode.unusual && previousMode != nil) {
        [self.safeSwitchController confirmMode:mode
                                  previousMode:previousMode
                                      rollback:^(ResolutionMode *rollbackMode) {
            [self.displayService setMode:rollbackMode];
        } keep:^{}];
    }

    [self rebuildMenu];
}

- (void)toggleFavorite:(NSMenuItem *)sender {
    NSDictionary *payload = sender.representedObject;
    ResolutionMode *mode = payload[@"mode"];
    NSString *displayKey = payload[@"displayKey"];
    if (![mode isKindOfClass:ResolutionMode.class] || ![displayKey isKindOfClass:NSString.class]) {
        return;
    }

    if ([self.favoritesStore isFavoriteMode:mode displayKey:displayKey]) {
        [self.favoritesStore removeFavoriteMode:mode displayKey:displayKey];
    } else {
        [self.favoritesStore addFavoriteMode:mode displayKey:displayKey];
    }

    [self rebuildMenu];
}

- (void)toggleLaunchAtLogin:(NSMenuItem *)sender {
    (void)sender;

    NSError *error = nil;
    if (![self.loginItemService toggleWithError:&error]) {
        [self showErrorWithTitle:@"Start at Login failed"
                         message:error.localizedDescription ?: @"macOS could not update the login item."];
    }

    [self rebuildMenu];
}

- (void)openLoginItemsSettings:(NSMenuItem *)sender {
    (void)sender;
    [self.loginItemService openSettings];
}

- (void)checkForUpdates:(NSMenuItem *)sender {
    (void)sender;
    [self.updateController checkForUpdates];
}

- (void)showAbout:(NSMenuItem *)sender {
    (void)sender;
    [NSApp activateIgnoringOtherApps:YES];

    NSString *version = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"";
    NSString *build = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"] ?: @"";

    NSAlert *alert = [NSAlert new];
    alert.alertStyle = NSAlertStyleInformational;
    alert.icon = [NSImage imageNamed:@"ResoSwitch"];
    alert.messageText = @"ResoSwitch";
    alert.informativeText = [NSString stringWithFormat:@"Version %@ (%@)\n\nA native menu bar app for quickly switching macOS display resolutions.", version, build];
    [alert addButtonWithTitle:@"OK"];
    [alert runModal];
}

- (void)showErrorWithTitle:(NSString *)title message:(NSString *)message {
    NSAlert *alert = [NSAlert new];
    alert.alertStyle = NSAlertStyleWarning;
    alert.messageText = title;
    alert.informativeText = message;
    [alert runModal];
}

@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc > 1 && strcmp(argv[1], "--unregister-login-item") == 0) {
            NSError *error = nil;
            BOOL ok = [SMAppService.mainAppService unregisterAndReturnError:&error];
            if (!ok && error != nil) {
                fprintf(stderr, "%s\n", error.localizedDescription.UTF8String);
                return 1;
            }
            return 0;
        }

        NSApplication *app = NSApplication.sharedApplication;
        AppDelegate *delegate = [AppDelegate new];
        app.delegate = delegate;
        [app run];
    }

    return 0;
}
