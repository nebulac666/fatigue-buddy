// Copyright 2026 nebulac666
// SPDX-License-Identifier: Apache-2.0

// Package the happy sprite as a macOS icon. Run from the repository root.
#import <Cocoa/Cocoa.h>

int main(void) {
    @autoreleasepool {
        NSImage *sheet = [[NSImage alloc] initWithContentsOfFile:@"Assets/MascotSheet.png"];
        if (!sheet) return 1;
        sheet.size = NSMakeSize(1536, 1024);
        NSString *folder = [NSTemporaryDirectory() stringByAppendingPathComponent:
            [NSUUID.UUID.UUIDString stringByAppendingPathExtension:@"iconset"]];
        if (![NSFileManager.defaultManager createDirectoryAtPath:folder
                withIntermediateDirectories:YES attributes:nil error:nil]) return 1;
        for (NSNumber *base in @[@16, @32, @128, @256, @512]) {
            for (NSUInteger scale = 1; scale <= 2; scale++) {
                NSUInteger pixels = base.unsignedIntegerValue * scale;
                NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                    pixelsWide:pixels pixelsHigh:pixels bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES
                    isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
                [NSGraphicsContext saveGraphicsState];
                NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap];
                NSAffineTransform *transform = NSAffineTransform.transform;
                [transform scaleBy:pixels / 1024.0];
                [transform concat];
                [[NSColor colorWithSRGBRed:0.09 green:0.16 blue:0.22 alpha:1] setFill];
                [[NSBezierPath bezierPathWithRoundedRect:NSMakeRect(72,72,880,880)
                    xRadius:188 yRadius:188] fill];
                [sheet drawInRect:NSMakeRect(95,95,834,834) fromRect:NSMakeRect(0,512,512,512)
                    operation:NSCompositingOperationSourceOver fraction:1];
                [NSGraphicsContext restoreGraphicsState];
                NSString *name = [NSString stringWithFormat:@"icon_%@x%@%@.png",
                    base, base, scale == 2 ? @"@2x" : @""];
                NSData *png = [bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
                if (![png writeToFile:[folder stringByAppendingPathComponent:name] atomically:YES]) return 1;
            }
        }
        NSTask *task = [NSTask new];
        task.launchPath = @"/usr/bin/iconutil";
        task.arguments = @[@"-c", @"icns", folder, @"-o", @"Assets/FatigueBuddy.icns"];
        [task launch];
        [task waitUntilExit];
        [NSFileManager.defaultManager removeItemAtPath:folder error:nil];
        return task.terminationStatus;
    }
}
