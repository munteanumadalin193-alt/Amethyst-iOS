#include <string.h>
#import "SurfaceViewController.h"
#import "authenticator/BaseAuthenticator.h"
#import "ios_uikit_bridge.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@implementation SurfaceViewController(Appearance)

- (void)profileRequest:(NSString *)method path:(NSString *)path body:(NSData *)body
                  type:(NSString *)type completion:(void (^)(NSDictionary *))completion {
    NSString *xuid = BaseAuthenticator.current.authData[@"xuid"];
    NSString *token = xuid.length ? [MicrosoftAuthenticator tokenDataOfProfile:xuid][@"accessToken"] : nil;
    if (!token.length || [token isEqual:@"offline"]) {
        showDialog(@"Skin & cape", @"Sign in with your Microsoft account first.");
        return;
    }
    NSString *base = @"https://api.minecraftservices.com/minecraft/profile";
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:
        [NSURL URLWithString:[base stringByAppendingString:path]]];
    request.HTTPMethod = method;
    request.HTTPBody = body;
    [request setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
    if (type) [request setValue:type forHTTPHeaderField:@"Content-Type"];
    [[NSURLSession.sharedSession dataTaskWithRequest:request completionHandler:
      ^(NSData *data, NSURLResponse *response, NSError *error) {
        NSInteger status = [(NSHTTPURLResponse *)response statusCode];
        id profile = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error || status < 200 || status >= 300) {
                showDialog(@"Skin & cape", error.localizedDescription ?: (status == 401 ?
                    @"Your session expired. Sign in again." :
                    [NSString stringWithFormat:@"Minecraft profile service returned %ld.", (long)status]));
            } else if (!completion) {
                showDialog(@"Skin & cape", @"Saved to your Minecraft profile. Rejoin to refresh your appearance.");
            } else if ([profile isKindOfClass:NSDictionary.class]) {
                completion(profile);
            } else {
                showDialog(@"Skin & cape", @"Minecraft returned an unreadable profile.");
            }
        });
    }] resume];
}

- (void)showAppearance {
    [self profileRequest:@"GET" path:@"" body:nil type:nil completion:^(NSDictionary *profile) {
        UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"Skin & cape"
            message:@"Changes apply to your Minecraft account." preferredStyle:UIAlertControllerStyleAlert];
        [menu addAction:[UIAlertAction actionWithTitle:@"Choose PNG skin" style:UIAlertActionStyleDefault
            handler:^(UIAlertAction *action) {
                UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
                    initForOpeningContentTypes:@[UTTypePNG] asCopy:YES];
                picker.delegate = self;
                [self presentViewController:picker animated:YES completion:nil];
            }]];
        [menu addAction:[UIAlertAction actionWithTitle:@"Reset skin" style:UIAlertActionStyleDestructive
            handler:^(UIAlertAction *action) {
                [self profileRequest:@"DELETE" path:@"/skins/active" body:nil type:nil completion:nil];
            }]];
        NSArray *capes = profile[@"capes"];
        if ([capes isKindOfClass:NSArray.class]) {
            for (NSDictionary *cape in capes) {
                if (![cape isKindOfClass:NSDictionary.class] || ![cape[@"id"] isKindOfClass:NSString.class]) continue;
                BOOL active = [cape[@"state"] isEqual:@"ACTIVE"];
                NSString *title = [NSString stringWithFormat:@"%@ %@", active ? @"Remove" : @"Wear", cape[@"alias"] ?: @"cape"];
                [menu addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault
                    handler:^(UIAlertAction *action) {
                        NSData *payload = active ? nil : [NSJSONSerialization dataWithJSONObject:
                            @{@"capeId":cape[@"id"]} options:0 error:NULL];
                        [self profileRequest:active ? @"DELETE" : @"PUT" path:@"/capes/active"
                            body:payload type:@"application/json" completion:nil];
                    }]];
            }
        }
        [menu addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:menu animated:YES completion:nil];
    }];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *file = urls.firstObject;
    NSNumber *size = nil;
    [file getResourceValue:&size forKey:NSURLFileSizeKey error:NULL];
    NSData *png = size && size.unsignedLongLongValue <= 1048576 ? [NSData dataWithContentsOfURL:file] : nil;
    if (png.length < 24 || memcmp(png.bytes, "\x89PNG\r\n\x1a\n", 8) != 0) {
        showDialog(@"Skin", @"Choose a PNG skin up to 1 MB.");
        return;
    }
    const uint8_t *b = png.bytes;
    if (memcmp(b+16, "\0\0\0\x40\0\0\0", 7) || (b[23] != 64 && b[23] != 32)) {
        showDialog(@"Skin", @"Choose a 64×64 or 64×32 skin.");
        return;
    }
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:@"Upload skin"
        message:@"Choose the arm model." preferredStyle:UIAlertControllerStyleAlert];
    for (NSString *model in @[@"classic", @"slim"]) {
        [menu addAction:[UIAlertAction actionWithTitle:model.capitalizedString style:UIAlertActionStyleDefault
            handler:^(UIAlertAction *action) {
                NSString *boundary = NSUUID.UUID.UUIDString;
                NSString *header = [NSString stringWithFormat:
                    @"--%@\r\nContent-Disposition: form-data; name=\"variant\"\r\n\r\n%@\r\n"
                    @"--%@\r\nContent-Disposition: form-data; name=\"file\"; filename=\"skin.png\"\r\n"
                    @"Content-Type: image/png\r\n\r\n", boundary, model.uppercaseString, boundary];
                NSMutableData *data = [[header dataUsingEncoding:NSUTF8StringEncoding] mutableCopy];
                [data appendData:png];
                [data appendData:[[NSString stringWithFormat:@"\r\n--%@--\r\n", boundary]
                    dataUsingEncoding:NSUTF8StringEncoding]];
                [self profileRequest:@"POST" path:@"/skins" body:data
                    type:[@"multipart/form-data; boundary=" stringByAppendingString:boundary] completion:nil];
            }]];
    }
    [menu addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:menu animated:YES completion:nil];
}
@end
