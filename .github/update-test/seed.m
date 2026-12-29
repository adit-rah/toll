// Loaded into the app under test on a simulator only: asks to notify, leaves reminders pending and
// Keychain items as an earlier version would, and lists both.
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <UserNotifications/UserNotifications.h>

static NSArray *accounts(void) {
  NSDictionary *q = @{(id)kSecClass : (id)kSecClassGenericPassword, (id)kSecMatchLimit : (id)kSecMatchLimitAll,
    (id)kSecReturnAttributes : @YES, (id)kSecReturnData : @YES, (id)kSecAttrSynchronizable : (id)kSecAttrSynchronizableAny};
  CFTypeRef found = NULL;
  OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)q, &found);
  if (status != errSecSuccess) return @[ [NSString stringWithFormat:@"status %d", (int)status] ];
  NSMutableArray *out = [NSMutableArray array];
  for (NSDictionary *item in (__bridge_transfer NSArray *)found) {
    [out addObject:[NSString stringWithFormat:@"%@/%@ %lu bytes", item[(id)kSecAttrService],
      item[(id)kSecAttrAccount], (unsigned long)[item[(id)kSecValueData] length]]];
  }
  return [out sortedArrayUsingSelector:@selector(compare:)];
}

__attribute__((constructor)) static void start(void) {
  NSString *path = NSProcessInfo.processInfo.environment[@"SEED"];
  if (!path) return;
  NSDictionary *seed = [NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:path] options:0 error:nil];
  NSString *out = seed[@"out"];
  for (NSArray *item in seed[@"keychain"]) {
    NSMutableDictionary *q = [@{(id)kSecClass : (id)kSecClassGenericPassword, (id)kSecAttrService : item[0],
      (id)kSecAttrAccount : item[1], (id)kSecAttrSynchronizable : @NO, (id)kSecUseDataProtectionKeychain : @YES} mutableCopy];
    SecItemDelete((__bridge CFDictionaryRef)q);
    q[(id)kSecValueData] = [[NSData alloc] initWithBase64EncodedString:item[2] options:0];
    q[(id)kSecAttrAccessible] = (id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;
    SecItemAdd((__bridge CFDictionaryRef)q, NULL);
  }
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
    UNUserNotificationCenter *center = UNUserNotificationCenter.currentNotificationCenter;
    void (^list)(void) = ^{
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        [center getPendingNotificationRequestsWithCompletionHandler:^(NSArray<UNNotificationRequest *> *pending) {
          NSArray *ids = [[pending valueForKey:@"identifier"] sortedArrayUsingSelector:@selector(compare:)];
          NSDictionary *result = @{@"pending" : ids, @"keychain" : accounts()};
          [[NSJSONSerialization dataWithJSONObject:result options:0 error:nil] writeToFile:out atomically:YES];
        }];
      });
    };
    if (![seed[@"notify"] count]) { list(); return; }
    [center requestAuthorizationWithOptions:UNAuthorizationOptionAlert completionHandler:^(BOOL granted, NSError *e) {
      for (NSString *name in seed[@"notify"]) {
        UNMutableNotificationContent *content = [UNMutableNotificationContent new];
        content.title = @"test";
        UNTimeIntervalNotificationTrigger *later = [UNTimeIntervalNotificationTrigger triggerWithTimeInterval:86400 repeats:NO];
        [center addNotificationRequest:[UNNotificationRequest requestWithIdentifier:name content:content trigger:later]
                 withCompletionHandler:nil];
      }
      list();
    }];
  });
}
