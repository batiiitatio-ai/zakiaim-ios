#ifndef ZK_MENU_H
#define ZK_MENU_H

#import <UIKit/UIKit.h>

@interface ZKMenu : NSObject
+ (instancetype)shared;
- (void)show;
- (void)refresh;
- (void)refreshStatus;
@end

#endif
