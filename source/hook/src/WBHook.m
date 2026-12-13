//
//  WBHook.m
//  Apps Manager iOS 27 support hook
//
//  Uses worse_query by Taj C (forcequit) and LaunchServices database parsing
//  adapted from WQ Files by kolbicz (GPL-3.0-or-later).
//

#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <sys/stat.h>
#import <sys/mount.h>
#import <stdatomic.h>

#import "WQAccess.h"
#import "WQLaunchServices.h"
#import "Hotd0gShim.h"

extern ssize_t fsgetpath(char *buf, size_t buflen, fsid_t *fsid, uint64_t objid);

static NSString *const WBStoreKey = @"WBLSStorePath";

static NSString *WBLocalized(NSString *key)
{
    static NSDictionary<NSString *, NSDictionary<NSString *, NSString *> *> *tables;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        tables = @{
            @"en": @{
                @"preparing": @"Preparing app data access", @"starting": @"Starting…",
                @"init_worse": @"Initializing worse_query…",
                @"init_hotd0g": @"Initializing hotd0g…",
                @"hotd0g_failed": @"hotd0g initialization failed. This iOS build is unsupported or the device is patched.",
                @"locating_ls": @"Locating LaunchServices database…",
                @"parsing_apps": @"Parsing application information…", @"building_list": @"Building application list…",
                @"loaded_apps": @"Loaded %lu apps", @"scanning_containers": @"Scanning system containers (first run may take a while)…",
                @"scanning_containers_short": @"Scanning system containers…", @"ls_found": @"LaunchServices database located",
                @"init_failed": @"Initialization Failed", @"ok": @"OK",
                @"no_group": @"No usable App Group; worse_query cannot run",
                @"no_group_hint": @"Re-sign with a certificate and provisioning profile that include an App Group entitlement.",
                @"no_ls": @"LaunchServices database not found",
                @"no_containers": @"The LaunchServices database returned no containers",
                @"exploit_method": @"Exploit method (restart)",
                @"exploit_auto": @"Auto",
                @"exploit_hotd0g": @"hotd0g only",
                @"exploit_worse": @"worse_query only",
            },
            @"zh-Hans": @{
                @"preparing": @"正在准备应用数据访问环境", @"starting": @"启动中…",
                @"init_worse": @"正在初始化 worse_query…",
                @"init_hotd0g": @"正在初始化 hotd0g…",
                @"hotd0g_failed": @"hotd0g 初始化失败。当前 iOS 版本不受支持，或设备已修复该漏洞。",
                @"locating_ls": @"正在定位 LaunchServices 数据库…",
                @"parsing_apps": @"正在解析应用信息…", @"building_list": @"正在建立应用列表…",
                @"loaded_apps": @"已加载 %lu 个应用", @"scanning_containers": @"正在扫描系统容器（首次可能较慢）…",
                @"scanning_containers_short": @"正在扫描系统容器…", @"ls_found": @"已定位 LaunchServices 数据库",
                @"init_failed": @"初始化失败", @"ok": @"好",
                @"no_group": @"未找到可用的 App Group，无法执行 worse_query",
                @"no_group_hint": @"请使用包含 App Group 权限的证书和描述文件重新签名。",
                @"no_ls": @"未找到 LaunchServices 数据库",
                @"no_containers": @"LaunchServices 数据库没有返回容器列表",
                @"exploit_method": @"漏洞利用方式（重启）",
                @"exploit_auto": @"自动",
                @"exploit_hotd0g": @"仅 hotd0g",
                @"exploit_worse": @"仅 worse_query",
            },
            @"zh-Hant": @{
                @"preparing": @"正在準備應用程式資料存取環境", @"starting": @"啟動中…",
                @"init_worse": @"正在初始化 worse_query…", @"locating_ls": @"正在定位 LaunchServices 資料庫…",
                @"parsing_apps": @"正在解析應用程式資訊…", @"building_list": @"正在建立應用程式列表…",
                @"loaded_apps": @"已載入 %lu 個應用程式", @"scanning_containers": @"正在掃描系統容器（首次可能較慢）…",
                @"scanning_containers_short": @"正在掃描系統容器…", @"ls_found": @"已定位 LaunchServices 資料庫",
                @"init_failed": @"初始化失敗", @"ok": @"好",
                @"no_group": @"找不到可用的 App Group，無法執行 worse_query",
                @"no_ls": @"找不到 LaunchServices 資料庫",
                @"no_containers": @"LaunchServices 資料庫沒有傳回容器列表",
            },
            @"ja": @{
                @"preparing": @"アプリデータへのアクセスを準備中", @"starting": @"起動中…",
                @"init_worse": @"worse_query を初期化中…", @"locating_ls": @"LaunchServices データベースを検索中…",
                @"parsing_apps": @"アプリ情報を解析中…", @"building_list": @"アプリ一覧を作成中…",
                @"loaded_apps": @"%lu 個のアプリを読み込みました", @"scanning_containers": @"システムコンテナをスキャン中（初回は時間がかかる場合があります）…",
                @"scanning_containers_short": @"システムコンテナをスキャン中…", @"ls_found": @"LaunchServices データベースを検出",
                @"init_failed": @"初期化に失敗しました", @"ok": @"OK",
                @"no_group": @"使用可能な App Group がないため worse_query を実行できません",
                @"no_ls": @"LaunchServices データベースが見つかりません",
                @"no_containers": @"LaunchServices データベースがコンテナを返しませんでした",
            },
            @"ko": @{
                @"preparing": @"앱 데이터 접근 준비 중", @"starting": @"시작 중…",
                @"init_worse": @"worse_query 초기화 중…", @"locating_ls": @"LaunchServices 데이터베이스 찾는 중…",
                @"parsing_apps": @"앱 정보 분석 중…", @"building_list": @"앱 목록 생성 중…",
                @"loaded_apps": @"앱 %lu개 로드됨", @"scanning_containers": @"시스템 컨테이너 스캔 중(첫 실행은 오래 걸릴 수 있음)…",
                @"scanning_containers_short": @"시스템 컨테이너 스캔 중…", @"ls_found": @"LaunchServices 데이터베이스 발견",
                @"init_failed": @"초기화 실패", @"ok": @"확인",
                @"no_group": @"사용 가능한 App Group이 없어 worse_query를 실행할 수 없습니다",
                @"no_ls": @"LaunchServices 데이터베이스를 찾을 수 없습니다",
                @"no_containers": @"LaunchServices 데이터베이스가 컨테이너를 반환하지 않았습니다",
            },
            @"es": @{
                @"preparing": @"Preparando el acceso a los datos de las apps", @"starting": @"Iniciando…",
                @"init_worse": @"Inicializando worse_query…", @"locating_ls": @"Localizando la base de datos de LaunchServices…",
                @"parsing_apps": @"Analizando la información de las apps…", @"building_list": @"Creando la lista de apps…",
                @"loaded_apps": @"%lu apps cargadas", @"scanning_containers": @"Escaneando contenedores del sistema (la primera vez puede tardar)…",
                @"scanning_containers_short": @"Escaneando contenedores del sistema…", @"ls_found": @"Base de datos de LaunchServices localizada",
                @"init_failed": @"Error de inicialización", @"ok": @"OK",
                @"no_group": @"No hay un App Group utilizable; worse_query no puede ejecutarse",
                @"no_ls": @"No se encontró la base de datos de LaunchServices",
                @"no_containers": @"La base de datos de LaunchServices no devolvió contenedores",
            },
            @"fr": @{
                @"preparing": @"Préparation de l’accès aux données des apps", @"starting": @"Démarrage…",
                @"init_worse": @"Initialisation de worse_query…", @"locating_ls": @"Localisation de la base LaunchServices…",
                @"parsing_apps": @"Analyse des informations des apps…", @"building_list": @"Création de la liste des apps…",
                @"loaded_apps": @"%lu apps chargées", @"scanning_containers": @"Analyse des conteneurs système (la première fois peut être long)…",
                @"scanning_containers_short": @"Analyse des conteneurs système…", @"ls_found": @"Base LaunchServices localisée",
                @"init_failed": @"Échec de l’initialisation", @"ok": @"OK",
                @"no_group": @"Aucun App Group utilisable ; worse_query ne peut pas s’exécuter",
                @"no_ls": @"Base de données LaunchServices introuvable",
                @"no_containers": @"La base LaunchServices n’a renvoyé aucun conteneur",
            },
            @"de": @{
                @"preparing": @"App-Datenzugriff wird vorbereitet", @"starting": @"Startet…",
                @"init_worse": @"worse_query wird initialisiert…", @"locating_ls": @"LaunchServices-Datenbank wird gesucht…",
                @"parsing_apps": @"App-Informationen werden analysiert…", @"building_list": @"App-Liste wird erstellt…",
                @"loaded_apps": @"%lu Apps geladen", @"scanning_containers": @"Systemcontainer werden gescannt (beim ersten Mal kann es dauern)…",
                @"scanning_containers_short": @"Systemcontainer werden gescannt…", @"ls_found": @"LaunchServices-Datenbank gefunden",
                @"init_failed": @"Initialisierung fehlgeschlagen", @"ok": @"OK",
                @"no_group": @"Keine nutzbare App Group; worse_query kann nicht ausgeführt werden",
                @"no_ls": @"LaunchServices-Datenbank nicht gefunden",
                @"no_containers": @"Die LaunchServices-Datenbank hat keine Container zurückgegeben",
            },
            @"ru": @{
                @"preparing": @"Подготовка доступа к данным приложений", @"starting": @"Запуск…",
                @"init_worse": @"Инициализация worse_query…", @"locating_ls": @"Поиск базы LaunchServices…",
                @"parsing_apps": @"Анализ информации о приложениях…", @"building_list": @"Создание списка приложений…",
                @"loaded_apps": @"Загружено приложений: %lu", @"scanning_containers": @"Сканирование системных контейнеров (в первый раз может занять время)…",
                @"scanning_containers_short": @"Сканирование системных контейнеров…", @"ls_found": @"База LaunchServices найдена",
                @"init_failed": @"Ошибка инициализации", @"ok": @"ОК",
                @"no_group": @"Нет доступной App Group; worse_query не может работать",
                @"no_ls": @"База LaunchServices не найдена",
                @"no_containers": @"База LaunchServices не вернула контейнеры",
            },
            @"ar": @{
                @"preparing": @"جارٍ تحضير الوصول إلى بيانات التطبيقات", @"starting": @"جارٍ البدء…",
                @"init_worse": @"جارٍ تهيئة worse_query…", @"locating_ls": @"جارٍ تحديد موقع قاعدة LaunchServices…",
                @"parsing_apps": @"جارٍ تحليل معلومات التطبيقات…", @"building_list": @"جارٍ إنشاء قائمة التطبيقات…",
                @"loaded_apps": @"تم تحميل %lu تطبيقًا", @"scanning_containers": @"جارٍ فحص حاويات النظام (قد يستغرق وقتًا في المرة الأولى)…",
                @"scanning_containers_short": @"جارٍ فحص حاويات النظام…", @"ls_found": @"تم تحديد موقع قاعدة LaunchServices",
                @"init_failed": @"فشل التهيئة", @"ok": @"حسنًا",
                @"no_group": @"لا توجد App Group صالحة؛ لا يمكن تشغيل worse_query",
                @"no_ls": @"لم يتم العثور على قاعدة LaunchServices",
                @"no_containers": @"لم تُرجع قاعدة LaunchServices أي حاويات",
            },
        };
    });
    NSString *language = NSLocale.preferredLanguages.firstObject.lowercaseString ?: @"en";
    NSString *code = @"en";
    if ([language hasPrefix:@"zh-hans"] || [language hasPrefix:@"zh-cn"] || [language hasPrefix:@"zh-sg"]) code = @"zh-Hans";
    else if ([language hasPrefix:@"zh-hant"] || [language hasPrefix:@"zh-tw"] || [language hasPrefix:@"zh-hk"] || [language hasPrefix:@"zh-mo"]) code = @"zh-Hant";
    else if ([language hasPrefix:@"ja"]) code = @"ja";
    else if ([language hasPrefix:@"ko"]) code = @"ko";
    else if ([language hasPrefix:@"es"]) code = @"es";
    else if ([language hasPrefix:@"fr"]) code = @"fr";
    else if ([language hasPrefix:@"de"]) code = @"de";
    else if ([language hasPrefix:@"ru"]) code = @"ru";
    else if ([language hasPrefix:@"ar"]) code = @"ar";
    NSDictionary *table = tables[code] ?: tables[@"en"];
    return table[key] ?: tables[@"en"][key] ?: key;
}

#pragma mark - App model

@interface WBAppInfo : NSObject
@property (nonatomic, copy) NSString *bundleID;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *containerPath;
@property (nonatomic, copy) NSString *bundlePath;
@property (nonatomic, copy) NSString *version;
@property (nonatomic) BOOL isSystem;
@property (nonatomic) BOOL sizeKnown;
@property (nonatomic) BOOL sizeQueued;
@property (nonatomic) unsigned long long dataSize;
@end

@implementation WBAppInfo
@end

#pragma mark - Fake LSApplicationProxy

@interface WBAppProxy : NSObject
@property (nonatomic, strong) WBAppInfo *info;
- (instancetype)initWithInfo:(WBAppInfo *)info;
@end

@implementation WBAppProxy

- (instancetype)initWithInfo:(WBAppInfo *)info
{
    if ((self = [super init])) _info = info;
    return self;
}

- (NSString *)bundleIdentifier { return self.info.bundleID; }
- (NSString *)applicationIdentifier { return self.info.bundleID; }
- (NSString *)localizedName { return self.info.name; }
- (NSString *)localizedNameForContext:(id)ctx { return self.info.name; }
- (NSString *)itemName { return self.info.name; }
- (NSString *)bundleVersion { return self.info.version.length ? self.info.version : @"null"; }
- (NSString *)shortVersionString
{
    if (self.info.version.length) return self.info.version;
    NSString *version = nil;
    if ([self.info.bundleID isEqualToString:NSBundle.mainBundle.bundleIdentifier]) {
        version = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]
               ?: [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"];
    }
    if (!version.length && self.info.bundlePath.length) {
        // A normal app cannot read another app's bundle. Ask worse_query for
        // the .app first; if that is refused, try the bundle container above.
        wq_grant(self.info.bundlePath);
        NSBundle *bundle = [NSBundle bundleWithPath:self.info.bundlePath];
        version = [bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]
               ?: [bundle objectForInfoDictionaryKey:@"CFBundleVersion"];
        if (!version.length) {
            wq_grant(self.info.bundlePath.stringByDeletingLastPathComponent);
            bundle = [NSBundle bundleWithPath:self.info.bundlePath];
            version = [bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"]
                   ?: [bundle objectForInfoDictionaryKey:@"CFBundleVersion"];
        }
    }
    self.info.version = version.length ? version : @"null";
    return self.info.version;
}
- (NSString *)applicationType { return self.info.isSystem ? @"System" : @"User"; }
- (NSString *)bundleType { return @"APP"; }
- (NSString *)platform { return @"iphoneos"; }
- (NSString *)minimumOSVersion { return @"12.0"; }
- (NSString *)sdkVersion { return @"17.0"; }
- (NSString *)bundleExecutable { return self.info.bundlePath.lastPathComponent.stringByDeletingPathExtension; }
- (NSString *)description { return [NSString stringWithFormat:@"<WBAppProxy: %@ %@>", self.info.name, self.info.bundleID]; }
- (NSUInteger)hash { return self.info.bundleID.hash; }
- (BOOL)isEqual:(id)other {
    if ([other isKindOfClass:WBAppProxy.class]) return [self.info.bundleID isEqualToString:((WBAppProxy *)other).info.bundleID];
    return [super isEqual:other];
}

- (NSURL *)bundleURL { return self.info.bundlePath.length ? [NSURL fileURLWithPath:self.info.bundlePath isDirectory:YES] : nil; }
- (NSURL *)bundleContainerURL { return self.bundleURL; }
- (NSURL *)dataContainerURL { return self.info.containerPath.length ? [NSURL fileURLWithPath:self.info.containerPath isDirectory:YES] : nil; }

- (NSNumber *)staticDiskUsage { return @(self.info.sizeKnown ? self.info.dataSize : 0); }
- (NSNumber *)dynamicDiskUsage
{
    if (!self.info.sizeKnown && self.info.containerPath.length) {
        unsigned long long bytes = 0;
        wq_measure_tree(self.info.containerPath, nil, &bytes);
        self.info.dataSize = bytes;
        self.info.sizeKnown = YES;
    }
    return @(self.info.sizeKnown ? self.info.dataSize : 0);
}
- (long long)bundleModTime
{
    NSArray *subpaths = @[@"", @"Documents", @"Library"];
    long long best = 0;
    for (NSString *sub in subpaths) {
        struct stat st;
        NSString *path = sub.length ? [self.info.containerPath stringByAppendingPathComponent:sub] : self.info.containerPath;
        BOOL ok = wq_stat(path, &st);
            if (ok && st.st_mtimespec.tv_sec > best) best = st.st_mtimespec.tv_sec;
    }
    if (best > 0) return best - 978307200;
    NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:self.info.containerPath error:nil];
    NSDate *date = attrs[NSFileModificationDate];
    return date ? (long long)date.timeIntervalSinceReferenceDate : 0;
}
- (NSNumber *)applicationDSID { return nil; }
- (NSNumber *)regulatoryFlags { return @0; }
- (NSNumber *)installType { return @0; }
- (NSArray *)deviceFamily { return @[@1, @2]; }

- (NSDictionary *)entitlements
{
    NSString *team = @"WB00000000";
    return @{
        @"application-identifier": [NSString stringWithFormat:@"%@.%@", team, self.info.bundleID],
        @"com.apple.developer.team-identifier": team,
        @"get-task-allow": @NO,
    };
}
- (NSDictionary *)groupContainerURLs
{
    id registry = [NSClassFromString(@"WBRegistry") performSelector:@selector(shared)];
    return (NSDictionary *)[registry performSelector:@selector(groupContainersForApp:) withObject:self.info];
}
- (NSArray *)appTags { return @[]; }
- (NSArray *)plugInKitPlugins { return @[]; }
- (NSDictionary *)iconsDictionary { return nil; }
- (id)iconDataForVariant:(id)variant { return nil; }
- (id)iconIsPrerendered { return @NO; }
- (id)containingBundle { return nil; }
- (id)progress { return nil; }
- (id)installProgress { return nil; }
- (id)storeCohortMetadata { return nil; }
- (id)vendorName { return nil; }
- (id)teamIdentifier { return nil; }
- (id)signerIdentity { return nil; }

- (BOOL)isInstalled { return YES; }
- (BOOL)isSystem { return self.info.isSystem; }
- (BOOL)isContainerized { return YES; }
- (BOOL)isHidden { return NO; }
- (BOOL)isDeletable { return YES; }
- (BOOL)isRestricted { return NO; }
- (BOOL)isLaunchable { return YES; }
- (BOOL)isPlaceholder { return NO; }
- (BOOL)placeholder { return NO; }
- (BOOL)isBetaApp { return NO; }
- (BOOL)isAdHocCodeSigned { return NO; }
- (BOOL)hasMIDBasedSINF { return NO; }
- (BOOL)hasAppID { return YES; }
- (BOOL)hasGroupContainers
{
    id registry = [NSClassFromString(@"WBRegistry") performSelector:@selector(shared)];
    NSDictionary *groups = (NSDictionary *)[registry performSelector:@selector(groupContainersForApp:) withObject:self.info];
    return groups.count > 0;
}
- (BOOL)hasParallelPlaceholder { return NO; }
- (BOOL)isAppClip { return NO; }
- (BOOL)isArcadeApp { return NO; }
- (BOOL)isWebApp { return NO; }
- (BOOL)isWrapped { return NO; }
- (BOOL)isMarketplace { return NO; }
- (BOOL)isEligibleForIcon { return YES; }
- (BOOL)isUpdateAvailable { return NO; }
- (BOOL)isValid { return YES; }
- (BOOL)appStoreVendable { return YES; }
- (BOOL)betaApp { return NO; }

@end

#pragma mark - Registry

@interface WBRegistry : NSObject
@property (atomic, readonly) BOOL ready;
@property (atomic, copy) NSArray<WBAppInfo *> *apps;
@property (atomic, copy) NSArray<WBAppProxy *> *proxies;
- (WBAppInfo *)appForBundleID:(NSString *)bundleID;
- (NSNumber *)cachedSizeForBundleID:(NSString *)bundleID;
- (void)requestSizeForApp:(WBAppInfo *)app;
- (void)refreshAllSizesWithCompletion:(void (^)(void))completion;
- (void)refreshSizeForBundleID:(NSString *)bundleID;
- (NSDictionary<NSString *, NSURL *> *)groupContainersForApp:(WBAppInfo *)app;
- (void)prepareWithProgress:(void (^)(double fraction, NSString *status))progress
                 completion:(void (^)(BOOL ok, NSString *message))completion;
+ (instancetype)shared;
@end

@interface WBRegistry ()
@property (atomic) BOOL ready;
@property (atomic, strong) NSMutableDictionary<NSString *, WBAppInfo *> *byBundleID;
@property (atomic, strong) NSMutableDictionary<NSString *, NSNumber *> *sizeCache;
@property (atomic) BOOL refreshingAllSizes;
@property (nonatomic, strong) dispatch_queue_t sizeQueue;
@property (nonatomic, strong) NSDictionary<NSString *, NSString *> *groupPathsByID;
@property (nonatomic, strong) NSMutableDictionary<NSString *, NSDictionary<NSString *, NSURL *> *> *groupCache;
@end

@protocol WBLProxyInfo <NSObject>
- (NSString *)bundleIdentifier;
- (NSString *)localizedName;
- (NSURL *)bundleURL;
- (NSURL *)dataContainerURL;
- (NSString *)shortVersionString;
@end

@implementation WBRegistry

+ (instancetype)shared
{
    static WBRegistry *registry;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ registry = [WBRegistry new]; });
    return registry;
}

- (instancetype)init
{
    if ((self = [super init])) {
        _byBundleID = [NSMutableDictionary new];
        _sizeCache = [NSMutableDictionary new];
        _sizeQueue = dispatch_queue_create("com.jbjf.appsmanager.size", DISPATCH_QUEUE_SERIAL);
        _groupCache = [NSMutableDictionary new];
        _apps = @[];
        _proxies = @[];
    }
    return self;
}

- (WBAppInfo *)appForBundleID:(NSString *)bundleID
{
    if (!bundleID.length) return nil;
    return self.byBundleID[bundleID];
}

- (NSNumber *)cachedSizeForBundleID:(NSString *)bundleID
{
    if (!bundleID.length) return nil;
    WBAppInfo *app = self.byBundleID[bundleID];
    if (app && app.sizeKnown) return @(app.dataSize);
    return nil;
}

- (NSDictionary<NSString *, NSURL *> *)groupContainersForApp:(WBAppInfo *)app
{
    if (!app.bundleID.length) return @{};
    @synchronized (self) {
        NSDictionary *cached = self.groupCache[app.bundleID];
        if (cached) return cached;
        if (!self.groupPathsByID) {
            NSMutableDictionary<NSString *, NSString *> *paths = [NSMutableDictionary new];
            NSString *root = @"/private/var/mobile/Containers/Shared/AppGroup";
            for (NSString *name in wq_list(root, NULL)) {
                if (name.length != 36) continue;
                NSString *path = [root stringByAppendingPathComponent:name];
                NSString *identifier = wq_container_label(path);
                if ([identifier hasPrefix:@"group."]) paths[identifier] = path;
            }
            self.groupPathsByID = paths;
        }
        NSMutableDictionary<NSString *, NSURL *> *result = [NSMutableDictionary new];
        for (NSString *groupID in self.groupPathsByID) {
            NSString *bare = [groupID substringFromIndex:6];
            BOOL match = [bare isEqualToString:app.bundleID] ||
                         [bare hasSuffix:[@"." stringByAppendingString:app.bundleID]] ||
                         [app.bundleID hasSuffix:[@"." stringByAppendingString:bare]];
            if (match) result[groupID] = [NSURL fileURLWithPath:self.groupPathsByID[groupID] isDirectory:YES];
        }
        self.groupCache[app.bundleID] = result;
        return result;
    }
}

static NSString *WBPrettifyBundleID(NSString *bundleID)
{
    NSString *last = [bundleID componentsSeparatedByString:@"."].lastObject ?: bundleID;
    NSString *name = [last stringByReplacingOccurrencesOfString:@"-" withString:@" "];
    name = [name stringByReplacingOccurrencesOfString:@"_" withString:@" "];
    if (name.length) name = [name stringByReplacingCharactersInRange:NSMakeRange(0, 1) withString:[name substringToIndex:1].uppercaseString];
    return name.length ? name : bundleID;
}

- (void)requestSizeForApp:(WBAppInfo *)app
{
    if (!app || app.sizeKnown || app.sizeQueued || self.refreshingAllSizes) return;
    app.sizeQueued = YES;
    dispatch_async(self.sizeQueue, ^{
        unsigned long long bytes = 0;
        if (app.containerPath.length) {
            wq_measure_tree(app.containerPath, nil, &bytes);
        }
        app.dataSize = bytes;
        app.sizeKnown = YES;
        app.sizeQueued = NO;
        @synchronized (self) {
            self.sizeCache[app.bundleID] = @(bytes);
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] postNotificationName:@"WBAppSizeDidUpdate" object:app];
        });
    });
}

// Re-measures every installed app's data container. The old sizes stay on
// screen until each new value is ready, so pulling down does not blank the list.
- (void)refreshAllSizesWithCompletion:(void (^)(void))completion
{
    NSArray<WBAppInfo *> *apps = self.apps;
    if (!apps.count) {
        if (completion) completion();
        return;
    }
    self.refreshingAllSizes = YES;
    for (WBAppInfo *app in apps) {
        app.sizeKnown = NO;
        app.sizeQueued = YES;
    }
    @synchronized (self) {
        [self.sizeCache removeAllObjects];
    }
    dispatch_async(self.sizeQueue, ^{
        for (WBAppInfo *app in apps) {
            @autoreleasepool {
                unsigned long long bytes = 0;
                if (app.containerPath.length) {
                    wq_measure_tree(app.containerPath, nil, &bytes);
                }
                app.dataSize = bytes;
                app.sizeKnown = YES;
                app.sizeQueued = NO;
                @synchronized (self) {
                    self.sizeCache[app.bundleID] = @(bytes);
                }
                dispatch_async(dispatch_get_main_queue(), ^{
                    [[NSNotificationCenter defaultCenter] postNotificationName:@"WBAppSizeDidUpdate" object:app];
                });
            }
        }
        self.refreshingAllSizes = NO;
        if (completion) dispatch_async(dispatch_get_main_queue(), completion);
    });
}

- (void)refreshSizeForBundleID:(NSString *)bundleID
{
    WBAppInfo *app = [self appForBundleID:bundleID];
    if (!app) return;
    app.sizeKnown = NO;
    app.sizeQueued = NO;
    [self requestSizeForApp:app];
    dispatch_async(self.sizeQueue, ^{
        NSLog(@"[WB] refreshed size %@: %llu", bundleID, app.dataSize);
    });
}

static void (^gWBScanProgressBlock)(int64_t done, int64_t total, BOOL finished);
static BOOL WBScanConfirmC(NSString *what, int64_t ids, double seconds) { return YES; }
static void WBScanProgressC(int64_t done, int64_t total, BOOL finished)
{
    if (gWBScanProgressBlock) gWBScanProgressBlock(done, total, finished);
}

static NSString *WBFindStoreWithProgress(void (^progress)(double, NSString *))
{
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSString *cached = [defaults stringForKey:WBStoreKey];
    if (cached.length) {
        struct stat st;
        if (wq_stat(cached, &st) && S_ISREG(st.st_mode)) {
            NSString *error = nil;
            NSData *head = wq_read(cached, 4, &error);
            if (head.length == 4 && memcmp(head.bytes, "bdsl", 4) == 0) return cached;
        }
    }

    NSString *probePath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"wb-inode-probe"];
    int fd = open(probePath.fileSystemRepresentation, O_CREAT | O_EXCL | O_WRONLY, 0600);
    if (fd < 0) return nil;
    struct stat st;
    struct statfs sfs;
    int ok = fstat(fd, &st) == 0 && fstatfs(fd, &sfs) == 0;
    close(fd);
    unlink(probePath.fileSystemRepresentation);
    if (!ok) return nil;

    fsid_t fsid = sfs.f_fsid;
    int64_t maxInode = st.st_ino + 200000;
    const int64_t chunkSize = 32768;
    int64_t chunks = (maxInode + chunkSize - 1) / chunkSize;
    __block int64_t nextChunk = 0;
    __block NSString *found = nil;
    __block BOOL stop = NO;
    NSLock *lock = [NSLock new];
    CFAbsoluteTime started = CFAbsoluteTimeGetCurrent();
    dispatch_apply(4, dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^(size_t worker) {
        fsid_t localFSID = fsid;
        char buf[1200];
        for (;;) {
            if (stop) return;
            [lock lock];
            int64_t c = nextChunk++;
            [lock unlock];
            if (c >= chunks) return;
            int64_t last = maxInode - c * chunkSize;
            int64_t first = MAX((int64_t)1, last - chunkSize + 1);
            for (int64_t ino = last; ino >= first; ino--) {
                if ((ino & 255) == 0 && (stop || CFAbsoluteTimeGetCurrent() - started > 20)) return;
                if (fsgetpath(buf, sizeof(buf), &localFSID, (uint64_t)ino) <= 0) continue;
                const char *name = strrchr(buf, '/');
                name = name ? name + 1 : buf;
                size_t len = strlen(name);
                if (len > 33 && strncmp(name, "com.apple.LaunchServices-", 25) == 0 &&
                    strcmp(name + len - 8, ".csstore") == 0) {
                    [lock lock];
                    if (!found) {
                        found = [NSString stringWithUTF8String:buf];
                        stop = YES;
                        if (progress) progress(0.35, WBLocalized(@"ls_found"));
                    }
                    [lock unlock];
                    return;
                }
            }
        }
    });
    if (found) {
        [defaults setObject:found forKey:WBStoreKey];
        [defaults synchronize];
        return found;
    }

    // Fallback: enumerate InternalDaemon containers by inode, then look in
    // each Library/Caches. This is slower (full scan) but only happens when
    // the LaunchServices database is not near the newest inode.
    if (progress) progress(0.10, WBLocalized(@"scanning_containers"));
    gWBScanProgressBlock = [^(int64_t done, int64_t total, BOOL finished) {
        if (progress && total > 0) progress(0.10 + 0.25 * ((double)done / (double)total), WBLocalized(@"scanning_containers_short"));
    } copy];
    wq_set_full_scan_ui(WBScanConfirmC, WBScanProgressC);
    NSArray *daemons = wq_enumerate(@"/private/var/mobile/Containers/Data/InternalDaemon", 0, nil,
                                    ^(int64_t done, int64_t total, NSUInteger foundCount) {
        if (progress && total > 0) progress(0.10 + 0.25 * ((double)done / (double)total), WBLocalized(@"scanning_containers_short"));
    });
    gWBScanProgressBlock = nil;
    for (NSString *daemon in daemons) {
        NSString *caches = [daemon stringByAppendingPathComponent:@"Library/Caches"];
        for (NSString *item in wq_list(caches, NULL)) {
            if (![item hasPrefix:@"com.apple.LaunchServices-"] || ![item hasSuffix:@".csstore"]) continue;
            NSString *candidate = [caches stringByAppendingPathComponent:item];
            NSString *error = nil;
            NSData *head = wq_read(candidate, 4, &error);
            if (head.length == 4 && memcmp(head.bytes, "bdsl", 4) == 0) {
                [defaults setObject:candidate forKey:WBStoreKey];
                [defaults synchronize];
                return candidate;
            }
        }
    }
    return nil;
}

static NSArray *(*gOrigAllInstalled)(id, SEL);

static BOOL gHotd0gData = NO;
static BOOL gHotd0gShared = NO;
static BOOL gHotd0gMedia = NO;
static NSString *const WBExploitModeKey = @"wb-exploit-mode";

// 0 = auto (hotd0g first, worse_query fallback)
// 1 = hotd0g only
// 2 = worse_query only
static NSInteger WBExploitMode(void)
{
    NSNumber *value = [NSUserDefaults.standardUserDefaults objectForKey:WBExploitModeKey];
    if (![value isKindOfClass:NSNumber.class]) return 0;
    NSInteger mode = value.integerValue;
    return (mode < 0 || mode > 2) ? 0 : mode;
}

static BOOL WBHotd0gResultOK(NSDictionary *result)
{
    return [result isKindOfClass:NSDictionary.class] && [result[@"ok"] boolValue];
}

static void WBHotd0gPrepare(void)
{
    if (WBExploitMode() == 2) return;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        @try {
            NSDictionary *connect = hd_connect();
            NSLog(@"[WB] hotd0g connect ok=%@ control=%@ error=%@",
                  connect[@"ok"], connect[@"control"], connect[@"error"] ?: @"none");
            if (!WBHotd0gResultOK(connect)) return;

            NSDictionary *data = hd_photos_grant(@"/private/var/mobile/Containers/Data");
            gHotd0gData = WBHotd0gResultOK(data);
            NSLog(@"[WB] hotd0g Data ok=%@ token=%@ resolved=%@ error=%@",
                  data[@"ok"], data[@"tokenClass"] ?: @"none", data[@"url"] ?: @"?",
                  data[@"error"] ?: data[@"detail"] ?: @"none");

            NSDictionary *shared = hd_photos_grant(@"/private/var/mobile/Containers/Shared");
            gHotd0gShared = WBHotd0gResultOK(shared);
            NSLog(@"[WB] hotd0g Shared ok=%@ token=%@ resolved=%@ error=%@",
                  shared[@"ok"], shared[@"tokenClass"] ?: @"none", shared[@"url"] ?: @"?",
                  shared[@"error"] ?: shared[@"detail"] ?: @"none");

            NSDictionary *media = hd_photos_grant(@"/private/var/mobile/Media");
            gHotd0gMedia = WBHotd0gResultOK(media);
            NSLog(@"[WB] hotd0g Media ok=%@ token=%@ resolved=%@ error=%@",
                  media[@"ok"], media[@"tokenClass"] ?: @"none", media[@"url"] ?: @"?",
                  media[@"error"] ?: media[@"detail"] ?: @"none");
        } @catch (NSException *exception) {
            NSLog(@"[WB] hotd0g exception: %@", exception.reason);
        }
    });
}

// Grant a specific path when the broad container grant did not cover it. The
// broad Data/Shared/Media grants are preferred; this is for unusual paths.
static void WBHotd0gAccess(NSString *path)
{
    if (!path.length) return;
    if ([path hasPrefix:@"/private/var/mobile/Containers/Data"] && gHotd0gData) return;
    if ([path hasPrefix:@"/private/var/mobile/Containers/Shared"] && gHotd0gShared) return;
    if ([path hasPrefix:@"/private/var/mobile/Media"] && gHotd0gMedia) return;
    if ([path hasPrefix:@"/private/var/mobile/Containers/"] ||
        [path hasPrefix:@"/private/var/mobile/Media"]) {
        NSDictionary *result = hd_photos_grant(path);
        NSLog(@"[WB] hotd0g access %@ -> ok=%@ token=%@", path, result[@"ok"], result[@"tokenClass"] ?: @"none");
        return;
    }
    // Explicit browser opens of Library/bundle paths: try a direct bookmark
    // grant first, then the LocalStorage inode route. This is never used
    // during bulk app-list construction.
    NSDictionary *result = hd_grant(path);
    if (!WBHotd0gResultOK(result)) result = hd_fid_grant(path);
    NSLog(@"[WB] hotd0g access %@ -> ok=%@ token=%@", path, result[@"ok"], result[@"tokenClass"] ?: @"none");
}

static BOOL WBHotd0gGrant(NSString *path)
{
    if (!path.length || WBExploitMode() == 2) return NO;
    // Bundle containers are outside hotd0g's supported roots. Do not attempt
    // per-bundle grants during list building; names come from LaunchServices.
    if ([path hasPrefix:@"/private/var/containers/Bundle/Application"] ||
        [path hasPrefix:@"/Applications/"]) return NO;
    WBHotd0gPrepare();
    if ([path hasPrefix:@"/private/var/mobile/Containers/Data"] && gHotd0gData) return YES;
    if ([path hasPrefix:@"/private/var/mobile/Containers/Shared"] && gHotd0gShared) return YES;
    if ([path hasPrefix:@"/private/var/mobile/Media"] && gHotd0gMedia) return YES;
    NSDictionary *result = nil;
    if ([path hasPrefix:@"/private/var/mobile/Containers/"] ||
        [path hasPrefix:@"/private/var/mobile/Media"]) {
        result = hd_photos_grant(path);
    } else {
        result = hd_grant(path);
    }
    return WBHotd0gResultOK(result);
}

static NSDictionary *WBReadInfoPlist(NSString *bundlePath)
{
    if (!bundlePath.length) return nil;
    NSString *path = [bundlePath stringByAppendingPathComponent:@"Info.plist"];
    NSData *data = wq_read(path, 2 * 1024 * 1024, NULL);
    if (!data) {
        wq_grant(bundlePath);
        data = wq_read(path, 2 * 1024 * 1024, NULL);
    }
    if (!data) return nil;
    id plist = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:nil];
    return [plist isKindOfClass:NSDictionary.class] ? plist : nil;
}

static NSString *WBInfoString(NSDictionary *info, NSArray<NSString *> *keys)
{
    for (NSString *key in keys) {
        id value = info[key];
        if ([value isKindOfClass:NSString.class] && [value length]) return value;
    }
    return nil;
}

static NSString *WBBundleIDFromContainerMetadata(NSString *container)
{
    NSString *path = [container stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"];
    wq_grant(container);
    wq_grant(path);
    NSData *data = wq_read(path, 256 * 1024, NULL);
    if (!data) return nil;
    id plist = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:nil];
    id identifier = [plist isKindOfClass:NSDictionary.class] ? plist[@"MCMMetadataIdentifier"] : nil;
    return [identifier isKindOfClass:NSString.class] ? identifier : nil;
}

static NSArray *WBOriginalInstalledApplications(void)
{
    Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
    if (!workspaceClass || !gOrigAllInstalled) return nil;
    id workspace = [workspaceClass respondsToSelector:@selector(defaultWorkspace)]
                 ? [workspaceClass performSelector:@selector(defaultWorkspace)] : nil;
    if (!workspace) return nil;
    @try {
        return gOrigAllInstalled(workspace, NSSelectorFromString(@"allInstalledApplications"));
    } @catch (__unused NSException *exception) {
        return nil;
    }
}


- (void)prepareWithProgress:(void (^)(double, NSString *))progress
                 completion:(void (^)(BOOL, NSString *))completion
{
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        if (progress) progress(0.02, WBLocalized(@"init_hotd0g"));
        // hotd0g gives a directory-scoped grant for the container tree, so the
        // app list can be read with a normal directory listing instead of an
        // inode sweep. Keep worse_query/full scan as a fallback.
        NSInteger mode = WBExploitMode();
        if (mode != 2) WBHotd0gPrepare();
        if (!gHotd0gData) {
            if (mode == 1) {
                if (completion) completion(NO, WBLocalized(@"hotd0g_failed"));
                return;
            }
            NSString *group = wq_app_group();
            if (!group.length) {
                if (completion) completion(NO, WBLocalized(@"no_group"));
                return;
            }
        }

        // LaunchServices is optional enrichment: names, bundle paths, and a
        // container->bundle-id map. The list itself comes from path traversal
        // below, so a missing or unreadable store no longer produces blank UI.
        if (progress) progress(0.08, WBLocalized(@"locating_ls"));
        NSString *store = WBFindStoreWithProgress(progress);
        NSMutableDictionary<NSString *, NSString *> *lsContainerToID = [NSMutableDictionary new];
        if (store.length) {
            [NSUserDefaults.standardUserDefaults setObject:store forKey:@"WQLaunchServicesStore"];
            [NSUserDefaults.standardUserDefaults synchronize];
            wq_display_names_reset_miss();
            wq_load_display_names();
            for (NSString *path in wq_ls_container_paths(store)) {
                NSString *bundleID = wq_bundle_id_for_container(path);
                if (bundleID.length) lsContainerToID[path] = bundleID;
            }
        }

        // The native LaunchServices API is independent of the CSStore parser
        // and still provides display names and bundle paths when the store is
        // missing or unreadable.
        NSMutableDictionary<NSString *, NSString *> *apiName = [NSMutableDictionary new];
        NSMutableDictionary<NSString *, NSString *> *apiBundle = [NSMutableDictionary new];
        NSMutableDictionary<NSString *, NSString *> *apiVersion = [NSMutableDictionary new];
        NSMutableDictionary<NSString *, NSString *> *apiContainerToID = [NSMutableDictionary new];
        for (id<WBLProxyInfo> proxy in WBOriginalInstalledApplications()) {
            NSString *bundleID = [proxy bundleIdentifier];
            if (!bundleID.length) continue;
            NSString *name = [proxy localizedName];
            if (name.length) apiName[bundleID] = name;
            NSURL *bundleURL = [proxy bundleURL];
            if (bundleURL.path.length) apiBundle[bundleID] = bundleURL.path;
            NSString *version = [proxy shortVersionString];
            if (version.length && ![version isEqualToString:@"null"]) apiVersion[bundleID] = version;
            NSURL *dataURL = [proxy dataContainerURL];
            if (dataURL.path.length) apiContainerToID[dataURL.path] = bundleID;
        }

        // With hotd0g the Data container root itself is already accessible, so
        // a normal directory listing is enough. Fall back to the full
        // worse_query path scan only when the direct grant is unavailable.
        if (progress) progress(0.25, WBLocalized(@"scanning_containers"));
        NSString *root = @"/private/var/mobile/Containers/Data/Application";
        NSArray<NSString *> *enumerated = nil;
        if (gHotd0gData) {
            enumerated = wq_list(root, NULL);
            NSLog(@"[WB] hotd0g directory listing: %lu entries", (unsigned long)enumerated.count);
        }
        if (!enumerated.count) {
            wq_set_full_scan_ui(WBScanConfirmC, WBScanProgressC);
            gWBScanProgressBlock = ^(int64_t done, int64_t total, BOOL __unused finished) {
                if (progress && total > 0) {
                    progress(0.25 + 0.35 * ((double)done / (double)total), WBLocalized(@"scanning_containers_short"));
                }
            };
            enumerated = wq_enumerate(root, 0, nil, ^(int64_t done, int64_t total, NSUInteger __unused count) {
                if (progress && total > 0) {
                    progress(0.25 + 0.35 * ((double)done / (double)total), WBLocalized(@"scanning_containers_short"));
                }
            });
            gWBScanProgressBlock = nil;
        }
        NSLog(@"[WB] app containers: %lu enumerated, %lu from LaunchServices API",
              (unsigned long)enumerated.count, (unsigned long)apiContainerToID.count);

        NSMutableOrderedSet<NSString *> *containerSet = [NSMutableOrderedSet orderedSet];
        for (NSString *path in enumerated) {
            if ([path.stringByDeletingLastPathComponent isEqualToString:root]) [containerSet addObject:path];
        }
        for (NSString *path in apiContainerToID.allKeys) {
            if ([path.stringByDeletingLastPathComponent isEqualToString:root]) [containerSet addObject:path];
        }
        for (NSString *path in lsContainerToID.allKeys) {
            if ([path.stringByDeletingLastPathComponent isEqualToString:root]) [containerSet addObject:path];
        }
        NSLog(@"[WB] containers: %lu enumerated, %lu API, %lu LaunchServices maps",
              (unsigned long)enumerated.count, (unsigned long)apiContainerToID.count, (unsigned long)lsContainerToID.count);
        if (!containerSet.count) {
            if (completion) completion(NO, WBLocalized(@"no_containers"));
            return;
        }
        if (progress) progress(0.65, WBLocalized(@"building_list"));

        NSMutableDictionary<NSString *, WBAppInfo *> *byID = [NSMutableDictionary new];
        NSMutableArray<WBAppInfo *> *apps = [NSMutableArray new];
        NSMutableArray<WBAppProxy *> *proxies = [NSMutableArray new];
        NSMutableDictionary<NSString *, NSDictionary *> *infoCache = [NSMutableDictionary new];
        NSUInteger missingLabels = 0;
        for (NSString *container in containerSet) {
            NSString *bundleID = apiContainerToID[container];
            if (!bundleID.length) bundleID = lsContainerToID[container];
            if (!bundleID.length) bundleID = wq_container_label(container);
            if (!bundleID.length) bundleID = WBBundleIDFromContainerMetadata(container);
            if (!bundleID.length) bundleID = wq_bundle_id_for_container(container);
            if (!bundleID.length || byID[bundleID]) {
                if (!bundleID.length) missingLabels++;
                continue;
            }

            NSString *bundlePath = apiBundle[bundleID];
            if (!bundlePath.length) bundlePath = wq_bundle_path_for_id(bundleID);
            NSString *name = apiName[bundleID];
            if (!name.length) name = wq_display_name(bundleID);
            NSDictionary *info = nil;
            if (!name.length && bundlePath.length) {
                info = infoCache[bundlePath];
                if (!info) {
                    info = WBReadInfoPlist(bundlePath);
                    if (info) infoCache[bundlePath] = info;
                }
                name = WBInfoString(info, @[@"CFBundleDisplayName", @"CFBundleName", @"CFBundleExecutable"]);
            }
            if (!name.length) name = WBPrettifyBundleID(bundleID);

            WBAppInfo *app = [WBAppInfo new];
            app.bundleID = bundleID;
            app.containerPath = container;
            app.bundlePath = bundlePath;
            app.version = apiVersion[bundleID];
            app.isSystem = [bundleID hasPrefix:@"com.apple."];
            app.name = name;
            byID[bundleID] = app;
            [apps addObject:app];
            [proxies addObject:[[WBAppProxy alloc] initWithInfo:app]];
        }

        if (!apps.count) {
            NSLog(@"[WB] built 0 apps from %lu containers; %lu without bundle id",
                  (unsigned long)containerSet.count, (unsigned long)missingLabels);
            if (completion) completion(NO, WBLocalized(@"no_containers"));
            return;
        }
        NSLog(@"[WB] built %lu apps from %lu containers; %lu without bundle id",
              (unsigned long)apps.count, (unsigned long)containerSet.count, (unsigned long)missingLabels);
        [apps sortUsingComparator:^NSComparisonResult(WBAppInfo *a, WBAppInfo *b) {
            return [a.name localizedStandardCompare:b.name];
        }];
        [proxies removeAllObjects];
        for (WBAppInfo *app in apps) [proxies addObject:[[WBAppProxy alloc] initWithInfo:app]];

        self.byBundleID = byID;
        self.apps = apps;
        self.proxies = proxies;
        self.ready = YES;
        if (progress) progress(1.0, [NSString stringWithFormat:WBLocalized(@"loaded_apps"), (unsigned long)apps.count]);
        if (completion) completion(YES, nil);
    });
}

@end

#pragma mark - Progress UI

@interface WBProgressViewController : UIViewController
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *percentLabel;
@property (nonatomic, strong) UIProgressView *progressView;
- (void)updateFraction:(double)fraction status:(NSString *)status;
@end

@implementation WBProgressViewController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.06 green:0.07 blue:0.09 alpha:1.0];
    UIView *card = [UIView new];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.backgroundColor = [UIColor colorWithRed:0.11 green:0.12 blue:0.15 alpha:1.0];
    card.layer.cornerRadius = 16;
    [self.view addSubview:card];

    UILabel *title = [UILabel new];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.text = @"Apps Manager";
    title.font = [UIFont systemFontOfSize:22 weight:UIFontWeightBold];
    title.textColor = UIColor.whiteColor;
    [card addSubview:title];

    UILabel *subtitle = [UILabel new];
    subtitle.translatesAutoresizingMaskIntoConstraints = NO;
    subtitle.text = WBLocalized(@"preparing");
    subtitle.font = [UIFont systemFontOfSize:13 weight:UIFontWeightRegular];
    subtitle.textColor = [UIColor colorWithWhite:0.65 alpha:1.0];
    [card addSubview:subtitle];

    self.progressView = [UIProgressView new];
    self.progressView.translatesAutoresizingMaskIntoConstraints = NO;
    self.progressView.progressTintColor = [UIColor colorWithRed:0.32 green:0.72 blue:1.0 alpha:1.0];
    self.progressView.trackTintColor = [UIColor colorWithWhite:0.22 alpha:1.0];
    [card addSubview:self.progressView];

    self.statusLabel = [UILabel new];
    self.statusLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    self.statusLabel.textColor = [UIColor colorWithWhite:0.75 alpha:1.0];
    self.statusLabel.numberOfLines = 2;
    self.statusLabel.text = WBLocalized(@"starting");
    [card addSubview:self.statusLabel];

    self.percentLabel = [UILabel new];
    self.percentLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.percentLabel.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightMedium];
    self.percentLabel.textColor = [UIColor colorWithWhite:0.75 alpha:1.0];
    self.percentLabel.textAlignment = NSTextAlignmentRight;
    self.percentLabel.text = @"0%";
    [card addSubview:self.percentLabel];

    [NSLayoutConstraint activateConstraints:@[
        [card.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [card.widthAnchor constraintEqualToConstant:300],
        [card.heightAnchor constraintEqualToConstant:190],
        [title.topAnchor constraintEqualToAnchor:card.topAnchor constant:24],
        [title.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:24],
        [title.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-24],
        [subtitle.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:6],
        [subtitle.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
        [subtitle.trailingAnchor constraintEqualToAnchor:title.trailingAnchor],
        [self.progressView.topAnchor constraintEqualToAnchor:subtitle.bottomAnchor constant:26],
        [self.progressView.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
        [self.progressView.trailingAnchor constraintEqualToAnchor:title.trailingAnchor],
        [self.statusLabel.topAnchor constraintEqualToAnchor:self.progressView.bottomAnchor constant:14],
        [self.statusLabel.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
        [self.statusLabel.trailingAnchor constraintEqualToAnchor:self.percentLabel.leadingAnchor constant:-8],
        [self.percentLabel.centerYAnchor constraintEqualToAnchor:self.statusLabel.centerYAnchor],
        [self.percentLabel.trailingAnchor constraintEqualToAnchor:title.trailingAnchor],
        [self.percentLabel.widthAnchor constraintEqualToConstant:44],
    ]];
}

- (void)updateFraction:(double)fraction status:(NSString *)status
{
    dispatch_async(dispatch_get_main_queue(), ^{
        double clamped = MAX(0.0, MIN(1.0, fraction));
        [self.progressView setProgress:(float)clamped animated:YES];
        self.percentLabel.text = [NSString stringWithFormat:@"%d%%", (int)round(clamped * 100)];
        if (status.length) self.statusLabel.text = status;
    });
}

@end

#pragma mark - Hooks

static NSArray *(*gOrigAllApplications)(id, SEL);
static id (*gOrigProxyForIdentifier)(id, SEL, NSString *);
static NSString *(*gOrigDataPath)(id, SEL);
static BOOL (*gOrigLdidInstalled)(id, SEL);
static void (*gOrigLoad)(id, SEL);
static NSString *(*gOrigFileSizeString)(id, SEL);
static void WBStartPreparation(void);
static BOOL (*gOrigDidFinishLaunching)(id, SEL, UIApplication *, NSDictionary *);
static CFAbsoluteTime gLaunchStarted;

static BOOL WBHookDidFinishLaunching(id self, SEL _cmd, UIApplication *application, NSDictionary *launchOptions)
{
    gLaunchStarted = CFAbsoluteTimeGetCurrent();
    // The original app shows a one-time "Message From Developer" alert that
    // competes with the launch progress sheet and makes the first run look
    // blank. The hook has its own launch status UI, so skip it.
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    [defaults setBool:YES forKey:@"FirstLaunch"];
    [defaults synchronize];
    BOOL result = gOrigDidFinishLaunching ? gOrigDidFinishLaunching(self, _cmd, application, launchOptions) : YES;
    WBStartPreparation();
    return result;
}

static __weak id gAppsTableViewController;
static WBProgressViewController *gProgressController;
static NSCondition *gReadyCondition;
static BOOL gPrepared;
static BOOL gPreparing;
static BOOL gWaitingForRoot;
static BOOL gReloadScheduled;

static BOOL WBWaitForRegistry(void)
{
    if (WBRegistry.shared.ready) return YES;
    if (!gReadyCondition) return NO;
    [gReadyCondition lock];
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:120];
    while (!WBRegistry.shared.ready && !gPrepared && deadline.timeIntervalSinceNow > 0) {
        [gReadyCondition waitUntilDate:deadline];
    }
    BOOL ready = WBRegistry.shared.ready;
    [gReadyCondition unlock];
    return ready;
}

static NSArray *WBHookAllInstalled(id self, SEL _cmd)
{
    if (gPreparing) return gOrigAllInstalled ? gOrigAllInstalled(self, _cmd) : @[];
    if (!WBRegistry.shared.ready && !NSThread.isMainThread) WBWaitForRegistry();
    NSArray *proxies = WBRegistry.shared.proxies;
    if (WBRegistry.shared.ready && proxies.count) return proxies;
    return gOrigAllInstalled ? gOrigAllInstalled(self, _cmd) : @[];
}

static NSArray *WBHookAllApplications(id self, SEL _cmd)
{
    if (gPreparing) return gOrigAllApplications ? gOrigAllApplications(self, _cmd) : @[];
    if (!WBRegistry.shared.ready && !NSThread.isMainThread) WBWaitForRegistry();
    NSArray *proxies = WBRegistry.shared.proxies;
    if (WBRegistry.shared.ready && proxies.count) return proxies;
    return gOrigAllApplications ? gOrigAllApplications(self, _cmd) : @[];
}

static id WBHookProxyForIdentifier(id self, SEL _cmd, NSString *bundleID)
{
    WBAppInfo *info = [WBRegistry.shared appForBundleID:bundleID];
    if (info && !info.isSystem) {
        return [[WBAppProxy alloc] initWithInfo:info];
    }
    return gOrigProxyForIdentifier ? gOrigProxyForIdentifier(self, _cmd, bundleID) : nil;
}

static NSString *WBHookDataPath(id self, SEL _cmd)
{
    NSString *path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/ADManager"];
    [NSFileManager.defaultManager createDirectoryAtPath:path withIntermediateDirectories:YES attributes:nil error:nil];
    return path;
}

static BOOL WBHookLdidInstalled(id self, SEL _cmd)
{
    // The original check only gates backups on a jailbreak ldid binary. The
    // data copy itself does not need it; keychain helpers are not used here.
    return YES;
}

static void WBReloadAppsTable(void)
{
    id vc = gAppsTableViewController;
    if (!vc) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        @try {
            UITableView *table = [vc valueForKey:@"tableView"];
            [table reloadData];
        } @catch (__unused NSException *exception) {}
    });
}

// The app list screen may be created just after preparation finishes. Re-ask
// it to rebuild a few times instead of relying on one exact race window.
static void WBRequestAppListReload(void)
{
    for (NSNumber *number in @[@0.2, @0.8, @1.6, @3.0, @5.0]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(number.doubleValue * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            id vc = gAppsTableViewController;
            SEL sel = NSSelectorFromString(@"reload");
            if (vc && [vc respondsToSelector:sel]) {
                NSLog(@"[WB] app-list reload tick %@", number);
                ((void (*)(id, SEL))objc_msgSend)(vc, sel);
            }
        });
    }
}

static void WBReloadOpenDetail(void)
{
    id appsVC = gAppsTableViewController;
    if (!appsVC) return;
    UINavigationController *nav = [(UIViewController *)appsVC navigationController];
    UIViewController *top = nav.topViewController;
    if (![top isKindOfClass:NSClassFromString(@"AppInfoTableViewController")]) return;
    SEL sel = NSSelectorFromString(@"reload");
    if ([top respondsToSelector:sel]) {
        ((void (*)(id, SEL))objc_msgSend)(top, sel);
    }
}

static BOOL gInDetailReload = NO;
static void (*gOrigDetailReload)(id, SEL);
static void WBHookDetailReload(id self, SEL _cmd)
{
    gInDetailReload = YES;
    @try {
        if (gOrigDetailReload) gOrigDetailReload(self, _cmd);
    } @finally {
        gInDetailReload = NO;
    }
}

static void WBHookLoad(id self, SEL _cmd)
{
    gAppsTableViewController = self;
    gOrigLoad(self, _cmd);
}

@protocol WBAppsTableRefresh <NSObject>
- (void)reload;
@end

static UIRefreshControl *WBRefreshControlInTable(UITableView *table)
{
    if (table.refreshControl) return table.refreshControl;
    for (UIView *view in table.subviews) {
        if ([view isKindOfClass:UIRefreshControl.class]) return (UIRefreshControl *)view;
    }
    return nil;
}

static void WBHookHandleRefresh(id self, SEL _cmd, UIRefreshControl *sender)
{
    UITableViewController *controller = (UITableViewController *)self;
    UITableView *table = controller.tableView;
    UIRefreshControl *control = [sender isKindOfClass:UIRefreshControl.class]
                              ? sender : WBRefreshControlInTable(table);
    // Start a full size scan and refresh the app list. The spinner stays until
    // all new sizes are in; old values remain visible while the scan runs.
    [WBRegistry.shared refreshAllSizesWithCompletion:^{
        NSLog(@"[WB] full size refresh done");
        WBReloadAppsTable();
        [control endRefreshing];
    }];
    [(id<WBAppsTableRefresh>)self reload];
    [table layoutIfNeeded];
}

static void (*gOrigSettingsViewDidLoad)(id, SEL);
static void WBHookSettingsViewDidLoad(id self, SEL _cmd)
{
    if (gOrigSettingsViewDidLoad) gOrigSettingsViewDidLoad(self, _cmd);
    @try {
        NSMutableArray *sections = [self valueForKey:@"sections"];
        if (![sections isKindOfClass:NSMutableArray.class]) return;
        NSMutableArray *targetItems = nil;
        for (NSMutableDictionary *section in sections) {
            if (![section isKindOfClass:NSMutableDictionary.class]) continue;
            NSArray *items = section[@"items"];
            for (NSDictionary *item in items) {
                if ([item[@"id"] isEqualToString:@"max-backups"]) {
                    targetItems = [items isKindOfClass:NSMutableArray.class] ? (NSMutableArray *)items : [items mutableCopy];
                    if ((id)targetItems != items) section[@"items"] = targetItems;
                    break;
                }
            }
            if (targetItems) break;
        }
        if (!targetItems) {
            NSMutableDictionary *section = [NSMutableDictionary dictionary];
            section[@"title"] = WBLocalized(@"exploit_method");
            targetItems = [NSMutableArray array];
            section[@"items"] = targetItems;
            [sections addObject:section];
        }
        for (NSDictionary *item in targetItems) {
            if ([item[@"id"] isEqualToString:WBExploitModeKey]) return;
        }
        NSDictionary *item = @{
            @"title": WBLocalized(@"exploit_method"),
            @"id": WBExploitModeKey,
            @"values": @[@0, @1, @2],
            @"titles": @[WBLocalized(@"exploit_auto"), WBLocalized(@"exploit_hotd0g"), WBLocalized(@"exploit_worse")],
        };
        [targetItems addObject:item];
        UITableView *table = [self valueForKey:@"tableView"];
        [table reloadData];
    } @catch (__unused NSException *exception) {
        NSLog(@"[WB] settings injection failed: %@", exception.reason);
    }
}

static NSString *WBHookFileSizeString(id self, SEL _cmd)
{    if ([self isKindOfClass:NSClassFromString(@"ApplicationItem")]) {
        if (gInDetailReload) return @"null";
        NSString *bundleID = nil;
        @try { bundleID = [self valueForKey:@"bundleId"]; } @catch (__unused NSException *exception) {}
        WBAppInfo *info = [WBRegistry.shared appForBundleID:bundleID];
        if (info && !info.isSystem) {
            if (!info.sizeKnown) {
                [WBRegistry.shared requestSizeForApp:info];
                if (info.dataSize == 0) return @"";
            }
            return [NSByteCountFormatter stringFromByteCount:(long long)info.dataSize
                                                   countStyle:NSByteCountFormatterCountStyleFile];
        }
    }
    return gOrigFileSizeString ? gOrigFileSizeString(self, _cmd) : @"";
}

static BOOL WBHookSignKCAccess(id self, SEL _cmd, id a, id b, id c) { return YES; }
static void WBHookBackupKeychain(id self, SEL _cmd, NSString *path)
{
    [@[] writeToFile:path atomically:YES];
}
static void WBHookNoopVoid(id self, SEL _cmd) {}
static void WBHookNoopVoid1(id self, SEL _cmd, id a) {}
static void WBHookNoopVoid3(id self, SEL _cmd, id a, id b, id c) {}

static id (*gOrigExceptionWithName)(id, SEL, NSString *, NSString *, NSDictionary *);
static id (*gOrigExceptionInit)(id, SEL, NSString *, NSString *, NSDictionary *);
static id WBHookExceptionWithName(id self, SEL _cmd, NSString *name, NSString *reason, NSDictionary *userInfo)
{
    NSLog(@"[WB] NSException named %@: %@", name, reason);
    if ([reason containsString:@"insertObject"] || [reason containsString:@"nil object"]) {
        NSLog(@"[WB] exception stack: %@", [NSThread callStackSymbols]);
    }
    return gOrigExceptionWithName ? gOrigExceptionWithName(self, _cmd, name, reason, userInfo) : nil;
}
static id WBHookExceptionInit(id self, SEL _cmd, NSString *name, NSString *reason, NSDictionary *userInfo)
{
    NSLog(@"[WB] NSException init %@: %@", name, reason);
    return gOrigExceptionInit ? gOrigExceptionInit(self, _cmd, name, reason, userInfo) : nil;
}
static void (*gOrigRaiseFormat)(id, SEL, NSString *, ...);
static void WBHookRaiseFormat(id self, SEL _cmd, NSString *format, ...)
{
    va_list ap;
    va_start(ap, format);
    NSString *reason = [[NSString alloc] initWithFormat:format arguments:ap];
    va_end(ap);
    NSLog(@"[WB] NSException raise: %@", reason);
    if (gOrigRaiseFormat) {
        va_list ap2;
        va_start(ap2, format);
        // Re-invoke the original with the same format and args.
        typedef void (*RaiseFn)(id, SEL, NSString *, ...);
        ((RaiseFn)gOrigRaiseFormat)(self, _cmd, @"%@", reason);
        va_end(ap2);
    }
}

static void (*gOrigCopyContainer)(id, SEL, id, id, id, id);
static void WBHookCopyContainer(id self, SEL _cmd, id container, id bundleId, id toPath, id bundleApp)
{
    @try {
        gOrigCopyContainer(self, _cmd, container, bundleId, toPath, bundleApp);
    } @catch (NSException *exception) {
        NSLog(@"[WB] copyDataContainer exception %@: %@ (container=%@ bundle=%@ to=%@ app=%@)",
              exception.name, exception.reason, container, bundleId, toPath, bundleApp);
        @throw;
    }
}

static NSString *(*gOrigExceptionName)(id, SEL);
static NSString *(*gOrigExceptionReason)(id, SEL);
static NSString *WBHookExceptionName(id self, SEL _cmd)
{
    NSString *value = gOrigExceptionName ? gOrigExceptionName(self, _cmd) : nil;
    NSString *reason = gOrigExceptionReason ? gOrigExceptionReason(self, @selector(reason)) : nil;
    NSLog(@"[WB] exception name queried: %@ reason=%@", value, reason);
    if ([reason containsString:@"insertObject"] || [reason containsString:@"nil object"]) {
        NSLog(@"[WB] exception stack: %@", [NSThread callStackSymbols]);
    }
    return value;
}
static NSString *WBHookExceptionReason(id self, SEL _cmd)
{
    NSString *value = gOrigExceptionReason ? gOrigExceptionReason(self, _cmd) : nil;
    NSLog(@"[WB] exception reason queried: %@", value);
    return value;
}

static void (*gOrigSetAppProxy)(id, SEL, id);
static void WBHookSetAppProxy(id self, SEL _cmd, id proxy)
{
    gOrigSetAppProxy(self, _cmd, proxy);
    NSString *bundleID = nil;
    @try { bundleID = [self valueForKey:@"bundleId"]; } @catch (__unused NSException *exception) {}
    WBAppInfo *info = [WBRegistry.shared appForBundleID:bundleID];
    if (info) {
        @try {
            [self setValue:info.containerPath forKey:@"documentPath"];
            // setAppProxy: only fills these from lstat, which fails for other
            // apps' bundle containers. Set them directly so the detail screen
            // can still show the bundle path and modification date.
            Ivar pathIvar = class_getInstanceVariable(NSClassFromString(@"FileItem"), "_filePath");
            if (pathIvar) object_setIvar(self, pathIvar, info.bundlePath);
            NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:info.containerPath error:nil];
            NSDate *date = attrs[NSFileModificationDate];
            if (!date) {
                struct stat st;
                if (wq_stat(info.containerPath, &st)) date = [NSDate dateWithTimeIntervalSince1970:st.st_mtimespec.tv_sec];
            }
            if (date) {
                Ivar dateIvar = class_getInstanceVariable(NSClassFromString(@"FileItem"), "_fileDate");
                if (dateIvar) object_setIvar(self, dateIvar, date);
            }
        } @catch (__unused NSException *exception) {}
    }
}

static NSString *(*gOrigByteCountString)(id, SEL, long long, NSInteger);
static NSString *WBHookByteCountString(id self, SEL _cmd, long long byteCount, NSInteger style)
{
    if (byteCount <= 0) return @"";
    return gOrigByteCountString ? gOrigByteCountString(self, _cmd, byteCount, style) : @"";
}

static void (*gOrigBackupApp)(id, SEL, id, id, void (^)(float), void (^)(BOOL, NSString *));
static void WBHookBackupApp(id self, SEL _cmd, id app, id icon, void (^progress)(float), void (^completion)(BOOL, NSString *))
{
    if (!icon) {
        icon = [UIImage imageWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"noicon" ofType:@"png" inDirectory:@"images"]];
        if (!icon) {
            UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(1, 1)];
            icon = [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
                [UIColor.whiteColor setFill];
                [ctx fillRect:CGRectMake(0, 0, 1, 1)];
            }];
        }
    }
    NSString *bundleID = nil;
    @try { bundleID = [app valueForKey:@"bundleId"]; } @catch (__unused NSException *exception) {}
    WBAppInfo *info = [WBRegistry.shared appForBundleID:bundleID];
    if (info) {
        WBHotd0gAccess(info.containerPath);
        wq_grant(info.containerPath);
        wq_grant([info.containerPath stringByAppendingPathComponent:@"Documents"]);
        wq_grant([info.containerPath stringByAppendingPathComponent:@"Library"]);
        for (NSURL *url in [WBRegistry.shared groupContainersForApp:info].allValues) {
            if (url.path.length) {
                WBHotd0gAccess(url.path);
                wq_grant(url.path);
            }
        }
    }
    void (^wrapped)(BOOL, NSString *) = ^(BOOL ok, NSString *message) {
        [WBRegistry.shared refreshSizeForBundleID:bundleID];
        if (completion) completion(ok, message);
    };
    if (gOrigBackupApp) gOrigBackupApp(self, _cmd, app, icon, progress, wrapped);
}

static void (*gOrigAddObject)(id, SEL, id);
static void (*gOrigInsertObject)(id, SEL, id, NSUInteger);
static void WBHookAddObject(id self, SEL _cmd, id object)
{
    if (!object) {
        NSLog(@"[WB] skipped nil addObject on %@", NSStringFromClass([self class]));
        return;
    }
    if (gOrigAddObject) gOrigAddObject(self, _cmd, object);
}
static void WBHookInsertObject(id self, SEL _cmd, id object, NSUInteger index)
{
    if (!object) {
        NSLog(@"[WB] skipped nil insertObject on %@", NSStringFromClass([self class]));
        return;
    }
    if (gOrigInsertObject) gOrigInsertObject(self, _cmd, object, index);
}

static void (*gOrigRestoreApp)(id, SEL, id, id, void (^)(float), void (^)(BOOL, NSString *));
static void WBHookRestoreApp(id self, SEL _cmd, id app, id backupInfo, void (^progress)(float), void (^completion)(BOOL, NSString *))
{
    NSString *bundleID = nil;
    @try { bundleID = [app valueForKey:@"bundleId"]; } @catch (__unused NSException *exception) {}
    WBAppInfo *info = [WBRegistry.shared appForBundleID:bundleID];
    if (info) {
        WBHotd0gAccess(info.containerPath);
        wq_grant(info.containerPath);
        wq_grant([info.containerPath stringByAppendingPathComponent:@"Documents"]);
        wq_grant([info.containerPath stringByAppendingPathComponent:@"Library"]);
        for (NSURL *url in [WBRegistry.shared groupContainersForApp:info].allValues) {
            if (url.path.length) {
                WBHotd0gAccess(url.path);
                wq_grant(url.path);
            }
        }
    }
    void (^finish)(BOOL, NSString *) = ^(BOOL ok, NSString *message) {
        [WBRegistry.shared refreshSizeForBundleID:bundleID];
        if (completion) completion(ok, message);
    };
    void (^wrapped)(BOOL, NSString *) = ^(BOOL ok, NSString *message) {
        if (ok || !info || ![backupInfo isKindOfClass:NSDictionary.class]) {
            finish(ok, message);
            return;
        }
        // The original keychain restore inserts nil keychain entries after
        // an empty keychain backup. Fall back to restoring Documents and
        // Library from the already extracted backup folder.
        NSString *name = backupInfo[@"name"];
        if (!name.length) {
            finish(NO, message ?: @"还原失败");
            return;
        }
        NSString *srcApp = [[NSHomeDirectory() stringByAppendingPathComponent:@"Documents/ADManager"]
                            stringByAppendingPathComponent:name];
        srcApp = [srcApp stringByAppendingPathComponent:bundleID];
        NSFileManager *fm = NSFileManager.defaultManager;
        if (![fm fileExistsAtPath:srcApp]) {
            finish(NO, message ?: @"还原失败：未找到解压后的备份");
            return;
        }
        wq_grant(info.containerPath);
        NSError *error = nil;
        BOOL success = YES;
        for (NSString *part in @[@"Documents", @"Library"]) {
            NSString *src = [srcApp stringByAppendingPathComponent:part];
            NSString *dst = [info.containerPath stringByAppendingPathComponent:part];
            if (![fm fileExistsAtPath:src]) continue;
            [fm removeItemAtPath:dst error:nil];
            if (![fm copyItemAtPath:src toPath:dst error:&error]) {
                success = NO;
                break;
            }
        }
        if (progress) progress(1.0f);
        finish(success, success ? nil : (error.localizedDescription ?: @"还原失败"));
    };
    if (gOrigRestoreApp) gOrigRestoreApp(self, _cmd, app, backupInfo, progress, wrapped);
}

static BOOL WBWipeDirectoryContents(NSString *path, unsigned long long *freed)
{
    NSArray<NSString *> *names = wq_list(path, NULL);
    if (!names) return NO;
    BOOL allOk = YES;
    for (NSString *name in names) {
        if ([name isEqualToString:@".com.apple.mobile_container_manager.metadata.plist"]) continue;
        if ([name isEqualToString:@"StoreKit"]) continue;   // keep receipts
        NSString *child = [path stringByAppendingPathComponent:name];
        struct stat st;
        if (!wq_stat(child, &st)) { allOk = NO; continue; }
        if (S_ISDIR(st.st_mode) && !wq_purge_contents(child, freed)) allOk = NO;
    }
    return allOk;
}

static void (*gOrigWipeDataContainer)(id, SEL, NSString *, NSString *, NSString *);
static void WBHookWipeDataContainer(id self, SEL _cmd, NSString *path, NSString *bundleID, NSString *bundleApp)
{
    if (path.length) {
        // The original implementation deletes with NSFileManager and only
        // falls back to the missing /usr/bin/ADMHelper. Grant the container
        // and use worse_query-backed deletion so other apps' data is removed.
        WBHotd0gAccess(path);
        wq_grant(path);
        unsigned long long freed = 0;
        BOOL purged = WBWipeDirectoryContents(path, &freed);
        NSLog(@"[WB] wipe %@: purge=%d freed=%llu", path, purged, freed);
    }
    // Let the original clear cached preferences and handle any remaining
    // root-level files.
    if (gOrigWipeDataContainer) gOrigWipeDataContainer(self, _cmd, path, bundleID, bundleApp);
}

static void (*gOrigWipeApp)(id, SEL, id, void (^)(float), void (^)(BOOL, NSString *));
static void WBHookWipeApp(id self, SEL _cmd, id app, void (^progress)(float), void (^completion)(BOOL, NSString *))
{
    NSString *bundleID = nil;
    @try { bundleID = [app valueForKey:@"bundleId"]; } @catch (__unused NSException *exception) {}
    void (^wrapped)(BOOL, NSString *) = ^(BOOL ok, NSString *message) {
        [WBRegistry.shared refreshSizeForBundleID:bundleID];
        if (completion) completion(ok, message);
    };
    if (gOrigWipeApp) gOrigWipeApp(self, _cmd, app, progress, wrapped);
}

extern void WBSetupWQFileUI(void);

static __weak UIViewController *gFileBrowserController;

@interface WBFileBrowserCloser : NSObject
@end
@implementation WBFileBrowserCloser
+ (void)close:(id)sender
{
    [gFileBrowserController dismissViewControllerAnimated:YES completion:nil];
}
@end

static UIViewController *WBTopViewController(void)
{
    UIWindow *window = UIApplication.sharedApplication.keyWindow;
    if (!window) {
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:UIWindowScene.class]) continue;
            for (UIWindow *candidate in ((UIWindowScene *)scene).windows) {
                if (candidate.isKeyWindow) { window = candidate; break; }
            }
        }
    }
    UIViewController *top = window.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    return top;
}

static void WBPresentFileBrowser(NSString *path)
{
    if (!path.length) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        WBHotd0gAccess(path);
        WBSetupWQFileUI();
        Class dirClass = NSClassFromString(@"WQDirViewController");
        id dirObject = [dirClass alloc];
        SEL initSelector = NSSelectorFromString(@"initWithPath:title:");
        typedef id (*InitFn)(id, SEL, NSString *, NSString *);
        dirObject = ((InitFn)[dirObject methodForSelector:initSelector])(dirObject, initSelector, path, nil);
        UIViewController *dir = (UIViewController *)dirObject;
        Class navClass = NSClassFromString(@"WQNavigationController");
        UINavigationController *nav = navClass ? [[navClass alloc] initWithRootViewController:dir]
                                              : [[UINavigationController alloc] initWithRootViewController:dir];
        [dir loadViewIfNeeded];
        dir.view.backgroundColor = UIColor.systemBackgroundColor;
        nav.view.backgroundColor = UIColor.systemBackgroundColor;
        nav.navigationBar.translucent = NO;
        UIBarButtonItem *done = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                              target:WBFileBrowserCloser.class
                                                                              action:@selector(close:)];
        dir.navigationItem.leftBarButtonItem = done;
        nav.modalPresentationStyle = UIModalPresentationFullScreen;
        gFileBrowserController = nav;
        [WBTopViewController() presentViewController:nav animated:YES completion:^{
            dir.navigationItem.leftBarButtonItem = done;
        }];
    });
}

#pragma mark - WQ file viewer hooks

static BOOL (*gOrigCanOpenURL)(id, SEL, NSURL *);
static void (*gOrigOpenURL)(id, SEL, NSURL *);
static void (*gOrigOpenURLOptions)(id, SEL, NSURL *, NSDictionary *, void (^)(BOOL));

static BOOL WBIsFilzaURL(NSURL *url)
{
    return [url.scheme.lowercaseString isEqualToString:@"filza"];
}

static NSString *WBPathFromFilzaURL(NSURL *url)
{
    NSString *string = url.absoluteString;
    NSString *prefix = @"filza://view";
    if ([string hasPrefix:prefix]) string = [string substringFromIndex:prefix.length];
    return [string stringByRemovingPercentEncoding];
}

static BOOL WBHookCanOpenURL(id self, SEL _cmd, NSURL *url)
{
    if (WBIsFilzaURL(url)) return YES;
    return gOrigCanOpenURL ? gOrigCanOpenURL(self, _cmd, url) : NO;
}

static void WBHookOpenURL(id self, SEL _cmd, NSURL *url)
{
    if (WBIsFilzaURL(url)) {
        WBPresentFileBrowser(WBPathFromFilzaURL(url));
        return;
    }
    if (gOrigOpenURL) gOrigOpenURL(self, _cmd, url);
}

static void WBHookOpenURLOptions(id self, SEL _cmd, NSURL *url, NSDictionary *options, void (^completion)(BOOL))
{
    if (WBIsFilzaURL(url)) {
        WBPresentFileBrowser(WBPathFromFilzaURL(url));
        if (completion) completion(YES);
        return;
    }
    if (gOrigOpenURLOptions) gOrigOpenURLOptions(self, _cmd, url, options, completion);
}

static NSInteger (*gOrigWQNumberOfRows)(id, SEL, UITableView *, NSInteger);
static NSInteger WBHookWQNumberOfRows(id self, SEL _cmd, UITableView *tableView, NSInteger section)
{
    NSInteger count = gOrigWQNumberOfRows ? gOrigWQNumberOfRows(self, _cmd, tableView, section) : 0;
    if (count < 0 || count > 100000) {
        NSLog(@"[WB] WQDirViewController rows=%ld section=%ld clamped", (long)count, (long)section);
        return 0;
    }
    return count;
}

static void WBInstallHooks(void)
{
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    if (![defaults objectForKey:WBExploitModeKey]) {
        [defaults setObject:@0 forKey:WBExploitModeKey];
        [defaults synchronize];
    }
    // hotd0g-only mode must not silently fall back to the legacy exploit.
    wq_set_legacy_fallback_enabled(WBExploitMode() != 1);
    // File operations prefer hotd0g; the legacy worse_query grant is the
    // fallback when the new path is unavailable.
    wq_set_grant_provider(^BOOL(NSString *path) {
        return WBHotd0gGrant(path);
    });
    Method exceptionMethod = class_getClassMethod(NSException.class, NSSelectorFromString(@"exceptionWithName:reason:userInfo:"));
    if (exceptionMethod) {
        gOrigExceptionWithName = (void *)method_getImplementation(exceptionMethod);
        method_setImplementation(exceptionMethod, (IMP)WBHookExceptionWithName);
    }
    Method exceptionInit = class_getInstanceMethod(NSException.class, NSSelectorFromString(@"initWithName:reason:userInfo:"));
    if (exceptionInit) {
        gOrigExceptionInit = (void *)method_getImplementation(exceptionInit);
        method_setImplementation(exceptionInit, (IMP)WBHookExceptionInit);
    }
    Method raiseFormat = class_getClassMethod(NSException.class, NSSelectorFromString(@"raise:format:"));
    if (raiseFormat) {
        gOrigRaiseFormat = (void *)method_getImplementation(raiseFormat);
        method_setImplementation(raiseFormat, (IMP)WBHookRaiseFormat);
    }
    Method excName = class_getInstanceMethod(NSException.class, NSSelectorFromString(@"name"));
    if (excName) {
        gOrigExceptionName = (void *)method_getImplementation(excName);
        method_setImplementation(excName, (IMP)WBHookExceptionName);
    }
    Method excReason = class_getInstanceMethod(NSException.class, NSSelectorFromString(@"reason"));
    if (excReason) {
        gOrigExceptionReason = (void *)method_getImplementation(excReason);
        method_setImplementation(excReason, (IMP)WBHookExceptionReason);
    }
    Method byteCount = class_getInstanceMethod(NSByteCountFormatter.class, NSSelectorFromString(@"stringFromByteCount:countStyle:"));
    if (byteCount) {
        gOrigByteCountString = (void *)method_getImplementation(byteCount);
        method_setImplementation(byteCount, (IMP)WBHookByteCountString);
    }
    Method byteCountClass = class_getClassMethod(NSByteCountFormatter.class, NSSelectorFromString(@"stringFromByteCount:countStyle:"));
    if (byteCountClass) {
        gOrigByteCountString = (void *)method_getImplementation(byteCountClass);
        method_setImplementation(byteCountClass, (IMP)WBHookByteCountString);
    }
    Class appClass = UIApplication.class;
    Method canOpen = class_getInstanceMethod(appClass, NSSelectorFromString(@"canOpenURL:"));
    if (canOpen) {
        gOrigCanOpenURL = (void *)method_getImplementation(canOpen);
        method_setImplementation(canOpen, (IMP)WBHookCanOpenURL);
    }
    Method openURL = class_getInstanceMethod(appClass, NSSelectorFromString(@"openURL:"));
    if (openURL) {
        gOrigOpenURL = (void *)method_getImplementation(openURL);
        method_setImplementation(openURL, (IMP)WBHookOpenURL);
    }
    Method openURLOptions = class_getInstanceMethod(appClass, NSSelectorFromString(@"openURL:options:completionHandler:"));
    if (openURLOptions) {
        gOrigOpenURLOptions = (void *)method_getImplementation(openURLOptions);
        method_setImplementation(openURLOptions, (IMP)WBHookOpenURLOptions);
    }
    Class wqDir = NSClassFromString(@"WQDirViewController");
    Method wqRows = class_getInstanceMethod(wqDir, NSSelectorFromString(@"tableView:numberOfRowsInSection:"));
    if (wqRows) {
        gOrigWQNumberOfRows = (void *)method_getImplementation(wqRows);
        method_setImplementation(wqRows, (IMP)WBHookWQNumberOfRows);
    }
    Class workspace = NSClassFromString(@"LSApplicationWorkspace");
    Method allInstalled = class_getInstanceMethod(workspace, NSSelectorFromString(@"allInstalledApplications"));
    if (allInstalled) {
        gOrigAllInstalled = (void *)method_getImplementation(allInstalled);
        method_setImplementation(allInstalled, (IMP)WBHookAllInstalled);
    }
    Method allApplications = class_getInstanceMethod(workspace, NSSelectorFromString(@"allApplications"));
    if (allApplications) {
        gOrigAllApplications = (void *)method_getImplementation(allApplications);
        method_setImplementation(allApplications, (IMP)WBHookAllApplications);
    }
    Class proxy = NSClassFromString(@"LSApplicationProxy");
    Method proxyForID = class_getClassMethod(proxy, NSSelectorFromString(@"applicationProxyForIdentifier:"));
    if (proxyForID) {
        gOrigProxyForIdentifier = (void *)method_getImplementation(proxyForID);
        method_setImplementation(proxyForID, (IMP)WBHookProxyForIdentifier);
    }

    Class backupList = NSClassFromString(@"BackupList");
    Method backupApp = class_getInstanceMethod(backupList, NSSelectorFromString(@"backupApp:iconImage:progress:withCompletion:"));
    if (backupApp) {
        gOrigBackupApp = (void *)method_getImplementation(backupApp);
        method_setImplementation(backupApp, (IMP)WBHookBackupApp);
    }
    Method restoreApp = class_getInstanceMethod(backupList, NSSelectorFromString(@"restoreApp:fromPathBackup:progress:withCompletion:"));
    if (restoreApp) {
        gOrigRestoreApp = (void *)method_getImplementation(restoreApp);
        method_setImplementation(restoreApp, (IMP)WBHookRestoreApp);
    }
    Method copyMethod = class_getInstanceMethod(backupList, NSSelectorFromString(@"copyDataContainerPath:bundleId:toPath:bundleApp:"));
    if (copyMethod) {
        gOrigCopyContainer = (void *)method_getImplementation(copyMethod);
        method_setImplementation(copyMethod, (IMP)WBHookCopyContainer);
    }
    Method dataPath = class_getClassMethod(backupList, NSSelectorFromString(@"dataPath"));
    if (dataPath) {
        gOrigDataPath = (void *)method_getImplementation(dataPath);
        method_setImplementation(dataPath, (IMP)WBHookDataPath);
    }
    Method ldid = class_getClassMethod(backupList, NSSelectorFromString(@"IsldidInstalled"));
    if (ldid) {
        gOrigLdidInstalled = (void *)method_getImplementation(ldid);
        method_setImplementation(ldid, (IMP)WBHookLdidInstalled);
    }
    struct { const char *name; IMP imp; } backupHooks[] = {
        { "signKCAccessWithAccessGroups:applicationGroups:appId:", (IMP)WBHookSignKCAccess },
        { "operationKCAccessBackupKeychain:", (IMP)WBHookBackupKeychain },
        { "operationKCAccessWipeKeychain", (IMP)WBHookNoopVoid },
        { "operationKCAccessRestoreKeychain:oldAppId:newAppId:teamId:applicationCroups:", (IMP)WBHookNoopVoid3 },
        { "backupPasteboardWithTeamID:backupPath:container:", (IMP)WBHookNoopVoid3 },
        { "wipePasteboardWithTeamID:", (IMP)WBHookNoopVoid1 },
        { "restorePasteboardWithTeamID:pasteboards:backupPath:", (IMP)WBHookNoopVoid3 },
    };
    for (size_t i = 0; i < sizeof(backupHooks)/sizeof(backupHooks[0]); i++) {
        Method m = class_getInstanceMethod(backupList, NSSelectorFromString([NSString stringWithUTF8String:backupHooks[i].name]));
        if (m) method_setImplementation(m, backupHooks[i].imp);
    }
    Method wipeData = class_getInstanceMethod(backupList, NSSelectorFromString(@"wipeDataContainerPath:bundleId:bundleApp:"));
    if (wipeData) {
        gOrigWipeDataContainer = (void *)method_getImplementation(wipeData);
        method_setImplementation(wipeData, (IMP)WBHookWipeDataContainer);
    }
    Method wipeApp = class_getInstanceMethod(backupList, NSSelectorFromString(@"wipeApp:progress:withCompletion:"));
    if (wipeApp) {
        gOrigWipeApp = (void *)method_getImplementation(wipeApp);
        method_setImplementation(wipeApp, (IMP)WBHookWipeApp);
    }

    Class appsVC = NSClassFromString(@"AppsTableViewController");
    Method load = class_getInstanceMethod(appsVC, NSSelectorFromString(@"load"));
    if (load) {
        gOrigLoad = (void *)method_getImplementation(load);
        method_setImplementation(load, (IMP)WBHookLoad);
    }
    Method handleRefresh = class_getInstanceMethod(appsVC, NSSelectorFromString(@"handleRefresh:"));
    if (handleRefresh) {
        method_setImplementation(handleRefresh, (IMP)WBHookHandleRefresh);
    }
    Class settingsVC = NSClassFromString(@"SettingsTableViewController");
    Method settingsViewDidLoad = class_getInstanceMethod(settingsVC, NSSelectorFromString(@"viewDidLoad"));
    if (settingsViewDidLoad) {
        gOrigSettingsViewDidLoad = (void *)method_getImplementation(settingsViewDidLoad);
        method_setImplementation(settingsViewDidLoad, (IMP)WBHookSettingsViewDidLoad);
    }
    Class fileItem = NSClassFromString(@"FileItem");
    (void)fileItem;
    Class appItem = NSClassFromString(@"ApplicationItem");
    Method appSizeString = class_getInstanceMethod(appItem, NSSelectorFromString(@"fileSizeString"));
    if (appSizeString) {
        gOrigFileSizeString = (void *)method_getImplementation(appSizeString);
        method_setImplementation(appSizeString, (IMP)WBHookFileSizeString);
    }
    Method setAppProxy = class_getInstanceMethod(appItem, NSSelectorFromString(@"setAppProxy:"));
    if (setAppProxy) {
        gOrigSetAppProxy = (void *)method_getImplementation(setAppProxy);
        method_setImplementation(setAppProxy, (IMP)WBHookSetAppProxy);
    }
    Class appInfoVC = NSClassFromString(@"AppInfoTableViewController");
    Method detailReload = class_getInstanceMethod(appInfoVC, NSSelectorFromString(@"reload"));
    if (detailReload) {
        gOrigDetailReload = (void *)method_getImplementation(detailReload);
        method_setImplementation(detailReload, (IMP)WBHookDetailReload);
    }

    Class appDelegate = NSClassFromString(@"AppDelegate");
    Method didFinish = class_getInstanceMethod(appDelegate, NSSelectorFromString(@"application:didFinishLaunchingWithOptions:"));
    if (didFinish) {
        gOrigDidFinishLaunching = (void *)method_getImplementation(didFinish);
        method_setImplementation(didFinish, (IMP)WBHookDidFinishLaunching);
    }

    gReadyCondition = [NSCondition new];
    [[NSNotificationCenter defaultCenter] addObserverForName:@"WBAppSizeDidUpdate" object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note) {
        if (gReloadScheduled) return;
        gReloadScheduled = YES;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 250 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            gReloadScheduled = NO;
            WBReloadAppsTable();
            WBReloadOpenDetail();
        });
    }];
}

static void WBRunDebugBackup(void)
{
    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    if (![args containsObject:@"--wb-autobackup"]) return;
    NSString *bundleID = @"com.jbjf.ave27";
    for (NSString *arg in args) {
        if ([arg hasPrefix:@"--wb-bundle="]) bundleID = [arg substringFromIndex:12];
    }
    WBAppInfo *info = [WBRegistry.shared appForBundleID:bundleID];
    if (!info) { NSLog(@"[WB] autobackup: no app %@", bundleID); return; }
    NSLog(@"[WB] autobackup: %@ container=%@", bundleID, info.containerPath);
    wq_grant(info.containerPath);
    Class itemClass = NSClassFromString(@"ApplicationItem");
    id item = [[itemClass alloc] init];
    [item setValue:bundleID forKey:@"bundleId"];
    [item setValue:[[WBAppProxy alloc] initWithInfo:info] forKey:@"appProxy"];
    [item setValue:info.containerPath forKey:@"documentPath"];
    Class backupClass = NSClassFromString(@"BackupList");
    id backup = [backupClass performSelector:@selector(sharedInstance)];
    SEL sel = NSSelectorFromString(@"backupApp:iconImage:progress:withCompletion:");
    typedef void (*BackupFn)(id, SEL, id, id, void (^)(float), void (^)(BOOL, NSString *));
    BackupFn fn = (BackupFn)[backup methodForSelector:sel];
    if (!fn) { NSLog(@"[WB] autobackup: no method"); return; }
    UIImage *icon = [UIImage imageWithContentsOfFile:[NSBundle.mainBundle pathForResource:@"noicon" ofType:@"png" inDirectory:@"images"]];
    if (!icon) {
        UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(1, 1)];
        icon = [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
            [UIColor.whiteColor setFill];
            [ctx fillRect:CGRectMake(0, 0, 1, 1)];
        }];
    }
    fn(backup, sel, item, nil, ^(float progress) {
        NSLog(@"[WB] autobackup progress %.2f", progress);
    }, ^(BOOL ok, NSString *message) {
        NSLog(@"[WB] autobackup done ok=%d message=%@", ok, message);
        NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:
                          [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/ADManager"] error:nil];
        NSLog(@"[WB] autobackup files: %@", files);
    });
}

static void WBRunDebugRestore(void)
{
    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    if (![args containsObject:@"--wb-autorestore"]) return;
    NSString *bundleID = @"com.jbjf.ave27";
    for (NSString *arg in args) {
        if ([arg hasPrefix:@"--wb-bundle="]) bundleID = [arg substringFromIndex:12];
    }
    WBAppInfo *info = [WBRegistry.shared appForBundleID:bundleID];
    if (!info) return;
    NSString *dir = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/ADManager"];
    NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:nil];
    NSString *backup = nil;
    for (NSString *name in files) {
        if ([name hasPrefix:[bundleID stringByAppendingString:@"_"]] && [name.pathExtension isEqualToString:@"adbk"]) backup = [dir stringByAppendingPathComponent:name];
    }
    if (!backup) { NSLog(@"[WB] autorestore: no backup"); return; }
    NSLog(@"[WB] autorestore: %@ from %@", bundleID, backup.lastPathComponent);
    wq_grant(info.containerPath);
    wq_grant([info.containerPath stringByAppendingPathComponent:@"Documents"]);
    wq_grant([info.containerPath stringByAppendingPathComponent:@"Library"]);
    Class itemClass = NSClassFromString(@"ApplicationItem");
    id item = [[itemClass alloc] init];
    [item setValue:bundleID forKey:@"bundleId"];
    [item setValue:[[WBAppProxy alloc] initWithInfo:info] forKey:@"appProxy"];
    [item setValue:info.containerPath forKey:@"documentPath"];
    Class backupClass = NSClassFromString(@"BackupList");
    id backupList = [backupClass performSelector:@selector(sharedInstance)];
    NSArray *backups = [backupList performSelector:@selector(backupsForApp:) withObject:bundleID];
    NSLog(@"[WB] backupsForApp: %@", backups);
    id backupInfo = backups.lastObject;
    if (!backupInfo) { NSLog(@"[WB] autorestore: no backup info"); return; }
    SEL sel = NSSelectorFromString(@"restoreApp:fromPathBackup:progress:withCompletion:");
    typedef void (*RestoreFn)(id, SEL, id, id, void (^)(float), void (^)(BOOL, NSString *));
    RestoreFn fn = (RestoreFn)[backupList methodForSelector:sel];
    if (!fn) { NSLog(@"[WB] autorestore: no method"); return; }
    fn(backupList, sel, item, backupInfo, ^(float progress) {
        NSLog(@"[WB] autorestore progress %.2f", progress);
    }, ^(BOOL ok, NSString *message) {
        NSLog(@"[WB] autorestore done ok=%d message=%@", ok, message);
    });
}

static void WBRunDebugWipe(void)
{
    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    if (![args containsObject:@"--wb-autowipe"]) return;
    NSString *bundleID = @"com.jbjf.ave27";
    for (NSString *arg in args) {
        if ([arg hasPrefix:@"--wb-bundle="]) bundleID = [arg substringFromIndex:12];
    }
    WBAppInfo *info = [WBRegistry.shared appForBundleID:bundleID];
    if (!info) { NSLog(@"[WB] autowipe: no app %@", bundleID); return; }
    NSLog(@"[WB] autowipe: %@ at %@", bundleID, info.containerPath);
    Class itemClass = NSClassFromString(@"ApplicationItem");
    id item = [[itemClass alloc] init];
    [item setValue:bundleID forKey:@"bundleId"];
    [item setValue:[[WBAppProxy alloc] initWithInfo:info] forKey:@"appProxy"];
    [item setValue:info.containerPath forKey:@"documentPath"];
    Class backupClass = NSClassFromString(@"BackupList");
    id backupList = [backupClass performSelector:@selector(sharedInstance)];
    SEL sel = NSSelectorFromString(@"wipeApp:progress:withCompletion:");
    typedef void (*WipeFn)(id, SEL, id, void (^)(float), void (^)(BOOL, NSString *));
    WipeFn fn = (WipeFn)[backupList methodForSelector:sel];
    if (!fn) { NSLog(@"[WB] autowipe: no method"); return; }
    fn(backupList, sel, item, ^(float progress) {
        NSLog(@"[WB] autowipe progress %.2f", progress);
    }, ^(BOOL ok, NSString *message) {
        NSLog(@"[WB] autowipe done ok=%d message=%@", ok, message);
        WBAppInfo *updated = [WBRegistry.shared appForBundleID:bundleID];
        NSLog(@"[WB] autowipe size=%llu known=%d", updated.dataSize, updated.sizeKnown);
    });
}

static void WBRunDebugShowDetail(void)
{
    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    NSString *bundleID = nil;
    for (NSString *arg in args) {
        if ([arg hasPrefix:@"--wb-show-detail="]) bundleID = [arg substringFromIndex:17];
    }
    if ([args containsObject:@"--wb-show-settings"]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            UIViewController *root = UIApplication.sharedApplication.keyWindow.rootViewController;
            if ([root isKindOfClass:UITabBarController.class]) ((UITabBarController *)root).selectedIndex = 2;
        });
        return;
    }
    for (NSString *arg in args) {
        if ([arg hasPrefix:@"--wb-url="]) {
            NSString *path = [arg substringFromIndex:9];
            NSString *string = [@"filza://view" stringByAppendingString:path];
            dispatch_async(dispatch_get_main_queue(), ^{
                [[UIApplication sharedApplication] openURL:[NSURL URLWithString:string]];
            });
            return;
        }
    }
    for (NSString *arg in args) {
        if ([arg hasPrefix:@"--wb-file="]) {
            WBPresentFileBrowser([arg substringFromIndex:10]);
            return;
        }
    }
    WBAppInfo *info = [WBRegistry.shared appForBundleID:bundleID];
    if (!info) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        Class itemClass = NSClassFromString(@"ApplicationItem");
        id item = [[itemClass alloc] init];
        [item setValue:bundleID forKey:@"bundleId"];
        [item setValue:[[WBAppProxy alloc] initWithInfo:info] forKey:@"appProxy"];
        [item setValue:info.containerPath forKey:@"documentPath"];
        id vc = [[NSClassFromString(@"AppInfoTableViewController") alloc] init];
        [vc setValue:item forKey:@"item"];
        UIWindow *window = UIApplication.sharedApplication.keyWindow;
        UIViewController *root = window.rootViewController;
        NSLog(@"[WB] show detail root=%@ nav=%@", root, ((UITabBarController *)root).selectedViewController);
        UINavigationController *nav = nil;
        if ([root isKindOfClass:UITabBarController.class]) nav = (UINavigationController *)((UITabBarController *)root).selectedViewController;
        if ([nav isKindOfClass:UINavigationController.class]) [nav pushViewController:vc animated:YES];
        else [root presentViewController:vc animated:YES completion:nil];
    });
}

static void WBRunDebugRefresh(void)
{
    if (![NSProcessInfo.processInfo.arguments containsObject:@"--wb-refresh-test"]) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        id vc = gAppsTableViewController;
        if (!vc) { NSLog(@"[WB] debug refresh: no apps table"); return; }
        UITableView *table = [(UITableViewController *)vc tableView];
        UIRefreshControl *control = WBRefreshControlInTable(table);
        [control beginRefreshing];
        ((void (*)(id, SEL, id))objc_msgSend)(vc, NSSelectorFromString(@"handleRefresh:"), control);
        NSLog(@"[WB] debug refresh started");
    });
}

static void WBStartPreparation(void)
{
    if (gPreparing || gPrepared) return;

    UIWindow *window = UIApplication.sharedApplication.keyWindow;
    if (!window) {
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:UIWindowScene.class]) continue;
            for (UIWindow *candidate in ((UIWindowScene *)scene).windows) {
                if (candidate.isKeyWindow) { window = candidate; break; }
            }
        }
    }
    UIViewController *root = window.rootViewController;
    if (!root) {
        // On a cold launch the window/root view may not exist yet. Wait for it
        // instead of running the preparation with no visible progress sheet.
        if (!gWaitingForRoot && CFAbsoluteTimeGetCurrent() - gLaunchStarted < 10) {
            gWaitingForRoot = YES;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
                gWaitingForRoot = NO;
                WBStartPreparation();
            });
            return;
        }
        if (!gWaitingForRoot) {
            // Last-resort fallback: start even without a presenter.
            gPreparing = YES;
            [WBRegistry.shared prepareWithProgress:nil completion:^(BOOL ok, NSString *message) {
                gPreparing = NO;
                gPrepared = YES;
                [gReadyCondition lock];
                [gReadyCondition broadcast];
                [gReadyCondition unlock];
            }];
        }
        return;
    }
    gPreparing = YES;
    [root loadViewIfNeeded];
    UIViewController *presenter = root;
    while (presenter.presentedViewController) presenter = presenter.presentedViewController;
    if (!gProgressController) {
        gProgressController = [WBProgressViewController new];
        gProgressController.modalPresentationStyle = UIModalPresentationOverFullScreen;
        [presenter presentViewController:gProgressController animated:YES completion:nil];
    }

    [WBRegistry.shared prepareWithProgress:^(double fraction, NSString *status) {
        [gProgressController updateFraction:fraction status:status];
    } completion:^(BOOL ok, NSString *message) {
        gPreparing = NO;
        gPrepared = YES;
        [gReadyCondition lock];
        [gReadyCondition broadcast];
        [gReadyCondition unlock];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (gProgressController) {
                [gProgressController dismissViewControllerAnimated:YES completion:nil];
                gProgressController = nil;
            }
            // The first load may have started before preparation finished and
            // received an empty native list. Rebuild it now that the registry
            // is ready, and retry once the list controller exists.
            WBRequestAppListReload();
            if (!ok && message.length) {
                NSString *detail = message;
                if ([message containsString:@"App Group"]) {
                    detail = [message stringByAppendingFormat:@"\n\n%@", WBLocalized(@"no_group_hint")];
                }
                UIAlertController *alert = [UIAlertController alertControllerWithTitle:WBLocalized(@"init_failed")
                                                                               message:detail
                                                                        preferredStyle:UIAlertControllerStyleAlert];
                [alert addAction:[UIAlertAction actionWithTitle:WBLocalized(@"ok") style:UIAlertActionStyleDefault handler:nil]];
                UIWindow *keyWindow = UIApplication.sharedApplication.keyWindow;
                [keyWindow.rootViewController presentViewController:alert animated:YES completion:nil];
            }
            [[NSNotificationCenter defaultCenter] postNotificationName:@"WBRegistryReady" object:nil];
            WBRunDebugBackup();
            WBRunDebugRestore();
            WBRunDebugWipe();
            WBRunDebugShowDetail();
            WBRunDebugRefresh();
        });
    }];
}

__attribute__((constructor))
static void WBHookInit(void)
{
    @autoreleasepool {
        gLaunchStarted = CFAbsoluteTimeGetCurrent();
        WBInstallHooks();
        dispatch_async(dispatch_get_main_queue(), ^{
            [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidFinishLaunchingNotification
                                                              object:nil
                                                               queue:NSOperationQueue.mainQueue
                                                          usingBlock:^(__unused NSNotification *note) {
                WBStartPreparation();
            }];
        });
    }
}
