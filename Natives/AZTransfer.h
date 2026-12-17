#pragma once
#import <Foundation/Foundation.h>
#include "amethyst_rust.h"

// Borrowed until the Rust batch joins all workers. Rust never calls this
// transport on the UI or rendering thread. NSURLSession owns TLS and retries.
typedef struct {
    __unsafe_unretained NSProgress *parent;
    __unsafe_unretained NSProgress *batch;
    BOOL authorized;
} AZTransfer;

static bool AZFetch(size_t context, const char *address, const char *path) {
    @autoreleasepool {
        AZTransfer *transfer = (AZTransfer *)context;
        if (transfer && (!transfer->authorized || transfer->parent.cancelled)) return false;
        NSURL *url = [NSURL URLWithString:@(address)];
        if (![url.scheme isEqual:@"https"]) return false;
        NSURL *dest = [NSURL fileURLWithPath:@(path)];
        dispatch_semaphore_t done = dispatch_semaphore_create(0);
        __block BOOL saved = NO;
        NSURLSessionDownloadTask *task = [NSURLSession.sharedSession downloadTaskWithURL:url
            completionHandler:^(NSURL *file, NSURLResponse *response, NSError *error) {
                if (!error && file && [response.URL.scheme isEqual:@"https"] &&
                    [(NSHTTPURLResponse *)response statusCode] == 200) {
                    NSFileManager *fm = NSFileManager.defaultManager;
                    // This is a private staging file. Rust verifies it before publishing.
                    saved = [fm removeItemAtURL:dest error:NULL] &&
                            [fm moveItemAtURL:file toURL:dest error:NULL];
                }
                dispatch_semaphore_signal(done);
            }];
        if (!task) return false;
        [task resume];
        while (dispatch_semaphore_wait(done, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC))) {
            if (transfer && transfer->parent.cancelled) [task cancel];
        }
        return saved;
    }
}
