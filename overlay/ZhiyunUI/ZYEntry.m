//
//  ZYEntry.m
//  ZhiyunUI
//
//  framework 被原 App 通过 LC_LOAD_DYLIB 加载时，这个 constructor 会在
//  dyld 加载阶段执行。此时 UIKit 还没建 window，所以只做「挂通知」，
//  等 App 第一次 didBecomeActive 再真正换 UI。
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

__attribute__((constructor))
static void ZYOverlayConstructor(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        // Swift 类在 ObjC 里叫 <Module>.<Class>
        Class cls = NSClassFromString(@"ZhiyunUI.ZhiyunOverlay");
        if (cls == Nil) {
            NSLog(@"[ZhiyunUI] overlay class not found, module name mismatch?");
            return;
        }
        SEL sel = NSSelectorFromString(@"install");
        if (![cls respondsToSelector:sel]) {
            NSLog(@"[ZhiyunUI] install selector missing");
            return;
        }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        [cls performSelector:sel];
#pragma clang diagnostic pop
        NSLog(@"[ZhiyunUI] overlay booted");
    });
}
