// VideoCompressor.m
#import "LTVideoCompressor.h"
#import <UIKit/UIKit.h>
#import "LTVideoInfo.h"
#import "LTCompressionVideoInfo.h"

NSUInteger LTGetFileSizeForURL(NSURL *fileURL, NSError **error) {

    NSDictionary<NSFileAttributeKey, id> *attributes = [[NSFileManager defaultManager] attributesOfItemAtPath:fileURL.path error:error];
    
    if (*error) {
        
        return 0;
    }
    
    return [attributes[NSFileSize] unsignedIntegerValue];
}

// 私有扩展，隐藏内部属性和方法
@interface LTVideoCompressor ()

// 压缩配置
@property (strong, nonatomic) LTVideoInfo *originVideoInfo;
@property (strong, nonatomic) LTCompressionVideoInfo *compressionVideoInfo;

// 控制变量
@property (assign, nonatomic) BOOL cancelled;
@property (strong, nonatomic) dispatch_queue_t compressionQueue;
@property (strong, nonatomic) NSURL *outputURL;

// 回调block
@property (copy, nonatomic) VideoCompressionProgressBlock progressBlock;
@property (copy, nonatomic) VideoCompressionCompletionBlock completionBlock;

@end

@implementation LTVideoCompressor

#pragma mark - 公开方法

+ (void)compressVideoWithURL:(NSURL *)videoURL
             maxVideoLength:(long long)maxVideoLength
              progressBlock:(VideoCompressionProgressBlock)progressBlock
            completionBlock:(VideoCompressionCompletionBlock)completionBlock {
    
    
    // 创建压缩器实例
    LTVideoCompressor *compressor = [[LTVideoCompressor alloc] init];
    
    // 存储回调block
    compressor.progressBlock = progressBlock;
    compressor.completionBlock = completionBlock;
    
    // 创建串行队列用于压缩任务
    compressor.compressionQueue = dispatch_queue_create("com.videocompressor.queue", DISPATCH_QUEUE_SERIAL);
    
    // 异步执行压缩任务
    dispatch_async(compressor.compressionQueue, ^{
        
        NSError *error = nil;
        compressor.originVideoInfo = [LTVideoInfo InstanceWithURL:videoURL error:&error];
        
        LTLog(@"videoInfo\n%@", compressor.originVideoInfo);
        if (error) {
            
            [compressor callCompletionOnMainThread:nil error:error];
            return;
        }
        
        // 计算压缩参数
        compressor.compressionVideoInfo = [compressor.originVideoInfo calculateCompressionParameters:maxVideoLength];
        LTLog(@"compressionParams\n%@", compressor.compressionVideoInfo);
        // 设置输出目录
        compressor.outputURL = [compressor setupOutputDirectory];
        if (!compressor.outputURL) {
            // 输出目录创建失败
            NSError *error = [NSError errorWithDomain:@"LTVideoCompressor"
                                                 code:1003
                                             userInfo:@{NSLocalizedDescriptionKey: @"无法创建输出目录"}];
            [compressor callCompletionOnMainThread:nil error:error];
            return;
        }
        
        // 执行压缩
        [compressor startCompression];
    });
}

#pragma mark - 私有方法

- (NSURL *)setupOutputDirectory {
    // 获取临时目录路径
    NSString *tempDir = NSTemporaryDirectory();
    
    // 创建压缩视频目录路径
    NSString *compressedDir = [tempDir stringByAppendingPathComponent:@"video_compressed"];
    
    // 创建文件管理器
    NSFileManager *fileManager = [NSFileManager defaultManager];
    
    // 检查目录是否存在，不存在则创建
    BOOL isDir;
    if (![fileManager fileExistsAtPath:compressedDir isDirectory:&isDir]) {
        NSError *error;
        BOOL created = [fileManager createDirectoryAtPath:compressedDir
                              withIntermediateDirectories:YES
                                               attributes:nil
                                                    error:&error];
        if (!created) {
            LTLog(@"创建目录失败: %@", error);
            return nil;
        }
    }
    
    NSString *fileName = @"compressed.mp4";
    NSString *outputPath = [compressedDir stringByAppendingPathComponent:fileName];
    
    // 删除已存在的文件
    if ([fileManager fileExistsAtPath:outputPath]) {
        NSError *error;
        [fileManager removeItemAtPath:outputPath error:&error];
    }
    
    return [NSURL fileURLWithPath:outputPath];
}

- (void)configVideoReader:(AVAssetReaderTrackOutput **)videoReaderOutput videoWriter:(AVAssetWriterInput **)videoWriterInput{
    
    // 准备视频轨道
    AVAssetTrack *videoTrack = [[self.originVideoInfo.asset tracksWithMediaType:AVMediaTypeVideo] firstObject];
    {
        LTCompressionVideoInfo *compressionVideoInfo = self.compressionVideoInfo;
        
        *videoReaderOutput = [AVAssetReaderTrackOutput assetReaderTrackOutputWithTrack:videoTrack
                                                                       outputSettings:self.originVideoInfo.videoReaderSettings];
        
        *videoWriterInput = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo
                                                              outputSettings:compressionVideoInfo.videoSettings];
        
        // 设置视频方向
        CGAffineTransform transform = videoTrack.preferredTransform;
        if (!CGAffineTransformIsIdentity(transform)) {
            (*videoWriterInput).transform = transform;
        }
        
        // 设置期望帧率
        (*videoWriterInput).mediaTimeScale = videoTrack.naturalTimeScale;
        
        [AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:*videoWriterInput
                                                                         sourcePixelBufferAttributes:compressionVideoInfo.pixelBufferAttributes];
    }
    
}

- (void)startCompression {
    
    NSError *error = nil;
    
    // 创建AVAssetReader
    AVAssetReader *assetReader = [[AVAssetReader alloc] initWithAsset:self.originVideoInfo.asset error:&error];
    if (error) {
        LTLog(@"创建AVAssetReader失败: %@", error);
        NSError *error = [NSError errorWithDomain:@"LTVideoCompressor"
                                             code:1004
                                         userInfo:@{NSLocalizedDescriptionKey: @"准备压缩资源失败[reader]"}];
        [self callCompletionOnMainThread:nil error:error];
        return;
    }
    
    // 创建AVAssetWriter
    AVAssetWriter *assetWriter = [[AVAssetWriter alloc] initWithURL:self.outputURL
                                                           fileType:AVFileTypeMPEG4
                                                              error:&error];
    if (error) {
        LTLog(@"创建AVAssetWriter失败: %@", error);
        NSError *error = [NSError errorWithDomain:@"LTVideoCompressor"
                                             code:1004
                                         userInfo:@{NSLocalizedDescriptionKey: @"准备压缩资源失败[write]"}];
        [self callCompletionOnMainThread:nil error:error];
        return;
    }
    
    AVAssetReaderTrackOutput *videoReaderOutput = nil;
    AVAssetWriterInput *videoWriterInput = nil;
    
    [self configVideoReader:&videoReaderOutput videoWriter:&videoWriterInput];
    
    if ([assetReader canAddOutput:videoReaderOutput]) {
        [assetReader addOutput:videoReaderOutput];
    }
    
    if ([assetWriter canAddInput:videoWriterInput]) {
        [assetWriter addInput:videoWriterInput];
    }
    // 准备音频轨道
    AVAssetReaderTrackOutput *audioReaderOutput = nil;
    AVAssetWriterInput *audioWriterInput = nil;
    
    LTAudioInfo *compressionAudioInfo = self.compressionVideoInfo.audioInfo;
    if (compressionAudioInfo) {
        
        AVAssetTrack *audioTrack = [[self.originVideoInfo.asset tracksWithMediaType:AVMediaTypeAudio] firstObject];
        if (audioTrack) {
            // 配置音频输出设置
            
            audioReaderOutput = [AVAssetReaderTrackOutput assetReaderTrackOutputWithTrack:audioTrack
                                                                           outputSettings:self.originVideoInfo.audioInfo.audioReaderSettings];
            
            if ([assetReader canAddOutput:audioReaderOutput]) {
                [assetReader addOutput:audioReaderOutput];
            }
            
            audioWriterInput = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeAudio
                                                                  outputSettings:compressionAudioInfo.audioCompressionSettings];
            
            if ([assetWriter canAddInput:audioWriterInput]) {
                [assetWriter addInput:audioWriterInput];
            }
        }
    }
    
    // 开始读取和写入
    BOOL readingStarted = [assetReader startReading];
    if (!readingStarted) {
        NSError *error = assetReader.error;
        LTLog(@"开始读取失败: %@", error);
        [self callCompletionOnMainThread:nil error:error];
        return;
    }
    
    BOOL writingStarted = [assetWriter startWriting];
    if (!writingStarted) {
        NSError *error = assetWriter.error;
        LTLog(@"开始写入失败: %@", error);
        [self callCompletionOnMainThread:nil error:error];
        return;
    }
    
    // 开始写入会话
    [assetWriter startSessionAtSourceTime:kCMTimeZero];
    
    // 创建调度组，用于等待视频和音频都完成
    dispatch_group_t processingGroup = dispatch_group_create();
    
    // 处理视频帧
    if (videoWriterInput) {
        
        dispatch_group_enter(processingGroup);
        
        [videoWriterInput requestMediaDataWhenReadyOnQueue:self.compressionQueue
                                                usingBlock:^{
            while (videoWriterInput.isReadyForMoreMediaData && !self.cancelled) {
                CMSampleBufferRef sampleBuffer = [videoReaderOutput copyNextSampleBuffer];
                
                if (sampleBuffer) {
                    // 获取样本缓冲的显示时间
                    CMTime presentationTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer);
                    
                    // 更新进度（在主线程）
                    float progress = CMTimeGetSeconds(presentationTime) / self.originVideoInfo.duration;
                    [self callProgressOnMainThread:progress];
                    
                    // 写入样本缓冲
                    BOOL appended = [videoWriterInput appendSampleBuffer:sampleBuffer];
                    
                    // 释放样本缓冲
                    CFRelease(sampleBuffer);
                    
                    if (!appended) {
                        LTLog(@"视频帧写入失败");
                        self.cancelled = YES;
                        NSError *error = [NSError errorWithDomain:@"LTVideoCompressor"
                                                             code:1006
                                                         userInfo:@{NSLocalizedDescriptionKey: @"视频帧写入失败"}];
                        [self callCompletionOnMainThread:self.outputURL error:error];
                        break;
                    }
                } else {
                    // 没有更多视频帧
                    [videoWriterInput markAsFinished];
                    dispatch_group_leave(processingGroup);
                    break;
                }
            }
        }];
    }
    
    // 处理音频帧
    if (audioWriterInput) {
        
        dispatch_group_enter(processingGroup);
        
        [audioWriterInput requestMediaDataWhenReadyOnQueue:self.compressionQueue
                                                usingBlock:^{
            while (audioWriterInput.isReadyForMoreMediaData && !self.cancelled) {
                CMSampleBufferRef sampleBuffer = [audioReaderOutput copyNextSampleBuffer];
                
                if (sampleBuffer) {
                    // 写入样本缓冲
                    BOOL appended = [audioWriterInput appendSampleBuffer:sampleBuffer];
                    
                    // 释放样本缓冲
                    CFRelease(sampleBuffer);
                    
                    if (!appended) {
                        LTLog(@"音频帧写入失败");
                        self.cancelled = YES;
                        NSError *error = [NSError errorWithDomain:@"LTVideoCompressor"
                                                             code:1006
                                                         userInfo:@{NSLocalizedDescriptionKey: @"音频帧写入失败"}];
                        [self callCompletionOnMainThread:self.outputURL error:error];
                        break;
                    }
                } else {
                    // 没有更多音频帧
                    [audioWriterInput markAsFinished];
                    dispatch_group_leave(processingGroup);
                    break;
                }
            }
        }];
    }
    
    // 等待所有处理完成
    dispatch_group_notify(processingGroup, self.compressionQueue, ^{
        
        if (self.cancelled) {
            // 取消压缩
            [assetWriter cancelWriting];
            [assetReader cancelReading];
            
            NSError *error = [NSError errorWithDomain:@"LTVideoCompressor"
                                                 code:1005
                                             userInfo:@{NSLocalizedDescriptionKey: @"压缩过程被取消"}];
            [self callCompletionOnMainThread:nil error:error];
        } else {
            // 完成写入
            [assetWriter finishWritingWithCompletionHandler:^{
                
                if (assetWriter.status == AVAssetWriterStatusCompleted) {
                    // 检查输出文件大小
                    NSError *fileError;
                    NSDictionary *fileAttributes = [[NSFileManager defaultManager]
                                                    attributesOfItemAtPath:self.outputURL.path
                                                    error:&fileError];
                    
                    if (!fileError) {
                        long long fileSize = [fileAttributes fileSize];
                        
#ifdef DEBUG
                        
                        float sizeRatio = (float)fileSize / self.compressionVideoInfo.maxVideoLength;
                        LTLog(@"压缩完成 - 文件大小: %.2fMB, 目标大小: %.2fMB, 比例: %.1f%%",
                        fileSize/1024.0/1024.0,
                        self.compressionVideoInfo.maxVideoLength/1024.0/1024.0,
                        sizeRatio * 100);
                        [self.class saveVideoWithPhotosFramework:self.outputURL];
#endif
                        if (fileSize <= self.compressionVideoInfo.maxVideoLength) {
                            [self callCompletionOnMainThread:self.outputURL error:nil];
                        } else {
                            // 文件大小不在目标范围内
                            NSString *errorMsg = [NSString stringWithFormat:@"文件大小(%.2fMB)不在目标范围内(<= %.2fMB)",
                                                  fileSize/1024.0/1024.0,
                                                  self.compressionVideoInfo.maxVideoLength/1024.0/1024.0];
                            
                            NSError *error = [NSError errorWithDomain:@"LTVideoCompressor"
                                                                 code:1006
                                                             userInfo:@{NSLocalizedDescriptionKey: errorMsg}];
                            [self callCompletionOnMainThread:self.outputURL error:error];
                        }
                    } else {
                        [self callCompletionOnMainThread:self.outputURL error:fileError];
                    }
                } else {
                    NSError *error = assetWriter.error;
                    LTLog(@"写入失败: %@", error);
                    [self callCompletionOnMainThread:nil error:error];
                }
                
                // 清理资源
                [self cleanupTemporaryFiles];
            }];
        }
    });
}

- (void)cleanupTemporaryFiles {

    self.originVideoInfo = nil;
    self.compressionVideoInfo = nil;
}

- (void)callProgressOnMainThread:(float)progress {
    
    if (self.progressBlock) {
        
        dispatch_async(dispatch_get_main_queue(), ^{
            
            self.progressBlock(progress);
        });
    }
}

- (void)callCompletionOnMainThread:(NSURL * _Nullable)outputURL
                             error:(NSError * _Nullable)error {
    
    if (self.completionBlock) {
        
        dispatch_async(dispatch_get_main_queue(), ^{
            self.completionBlock(outputURL, error);
        });
    }
}

+ (void)saveVideoWithPhotosFramework:(NSURL *)videoFileURL {
    // 检查权限
    PHAuthorizationStatus status = [PHPhotoLibrary authorizationStatus];
    if (status != PHAuthorizationStatusAuthorized) {
        
        [PHPhotoLibrary requestAuthorization:^(PHAuthorizationStatus status) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (status == PHAuthorizationStatusAuthorized) {
                    
                    [self saveVideoWithPhotosFramework:videoFileURL];
                } else {
                    // 用户拒绝，提示用户去设置中开启
                    LTLog(@"用户拒绝了相册访问权限 %ld", (long)status);
                }
            });
        }];
        
        return;
    }
    
    NSString *customAlbumName = @"压缩视频";
    PHAssetCollection *collection = [self getAlbumWithName:customAlbumName];
    
    // 使用 performChanges 来保存，这是一个异步操作[citation:6]
    [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
        // 创建视频保存请求
        PHAssetChangeRequest *changeRequest = [PHAssetChangeRequest creationRequestForAssetFromVideoAtFileURL:videoFileURL];
        
        if (collection) {
            
            PHAssetCollectionChangeRequest *albumChangeRequest = [PHAssetCollectionChangeRequest changeRequestForAssetCollection:collection];
            [albumChangeRequest addAssets:@[changeRequest.placeholderForCreatedAsset]];
        }
    } completionHandler:^(BOOL success, NSError * _Nullable error) {
       
        dispatch_async(dispatch_get_main_queue(), ^{
            
            if (success) {
                LTLog(@"视频已成功保存到相册");
                // 更新UI，提示成功
            } else {
                LTLog(@"保存视频失败: %@", error.localizedDescription);
                // 处理错误，提示用户
            }
        });
    }];
}

// 辅助方法：获取或创建自定义相册（如果不需要保存到自定义相册，可忽略）
+ (PHAssetCollection *)getAlbumWithName:(NSString *)albumName{
    
    if (!albumName || albumName.length == 0) {
        return nil;
    }
    
    PHFetchResult *collections = [PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeAlbum
                                                                          subtype:PHAssetCollectionSubtypeAny
                                                                          options:nil];
    
    for (PHAssetCollection *collection in collections) {
        if ([collection.localizedTitle isEqualToString:albumName]) {
            return collection;
        }
    }
    
    // 没找到，就创建新的
    
    __block NSString *localIdentifier = nil;
    NSError *error = nil;
    
    [[PHPhotoLibrary sharedPhotoLibrary] performChangesAndWait:^{
        
        PHAssetCollectionChangeRequest *createAlbumRequest = [PHAssetCollectionChangeRequest creationRequestForAssetCollectionWithTitle:albumName];
        localIdentifier = createAlbumRequest.placeholderForCreatedAssetCollection.localIdentifier;
    } error:&error];
    
    if (error) {
        LTLog(@"创建相册失败: %@", error);
        return nil;
    }
    
    if (localIdentifier) {
        PHFetchResult *result = [PHAssetCollection fetchAssetCollectionsWithLocalIdentifiers:@[localIdentifier] options:nil];
        return result.firstObject;
    }
    
    return nil;
}

@end
