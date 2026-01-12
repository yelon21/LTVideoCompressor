//
//  LTVideoInfo.m
//  VideoCompress
//
//  Created by 龙 on 10/26/24.
//

#import "LTVideoInfo.h"

@implementation LTVideoInfo

- (instancetype)init {
    self = [super init];
    if (self) {
        _videoSize = CGSizeZero;
        _duration = 0;
        _frameRate = 0;
        _videoBitrate = 0;
        _audioInfo = nil;
        _estimatedFileSize = 0;
//        _preferredTransformSize = CGSizeZero;
        _videoReaderSettings = @{
            (id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_32ARGB),
            (id)kCVPixelBufferIOSurfacePropertiesKey: @{}
        };
    }
    return self;
}

+ (instancetype)InstanceWithURL:(NSURL *)videoUrl error:(NSError **)error{
    
    AVAsset *asset = [AVAsset assetWithURL:videoUrl];
    
    // 获取视频轨道
    NSArray *videoTracks = [asset tracksWithMediaType:AVMediaTypeVideo];
    
    if (videoTracks.count == 0) {
        
        *error = [NSError errorWithDomain:@"VideoCompressor"
                                     code:1001
                                 userInfo:@{NSLocalizedDescriptionKey: @"视频文件不包含视频轨道"}];
        return nil;
    }
    
    // 获取时长
    Float64 duration = CMTimeGetSeconds(asset.duration);
    
    if (duration <= 0) {
        // 无效的视频时长
        *error = [NSError errorWithDomain:@"VideoCompressor"
                                             code:1002
                                         userInfo:@{NSLocalizedDescriptionKey: @"视频时长无效"}];
        return nil;
    }
    
    AVAssetTrack *videoTrack = videoTracks.firstObject;
    
    // 获取音频轨道
    NSArray *audioTracks = [asset tracksWithMediaType:AVMediaTypeAudio];
    AVAssetTrack *audioTrack = nil;
    if(audioTracks.count > 0){
        audioTrack = audioTracks.firstObject;
    }
    
    LTVideoInfo *videoInfo = [[LTVideoInfo alloc] init];
    videoInfo.asset = asset;
    // 获取时长
    videoInfo.duration = duration;
    [videoInfo initWithTrack:videoTrack audioTrack:audioTrack];
    
    {
        NSError *fileError = nil;
        NSDictionary<NSFileAttributeKey, id> *attributes = [[NSFileManager defaultManager] attributesOfItemAtPath:videoUrl.path error:&fileError];
        
        if (fileError) {
            LTLog(@"获取文件大小失败: %@", fileError);
            videoInfo.fileSize = 0;
        }else{
            
            videoInfo.fileSize = [attributes[NSFileSize] unsignedIntegerValue];
        }
    }
    
    // 估算文件大小（如果无法获取比特率，则使用实际文件大小）
    if (videoInfo.videoBitrate > 0 || videoInfo.audioInfo.audioBitrate > 0) {
        videoInfo.estimatedFileSize = (NSUInteger)((videoInfo.videoBitrate + videoInfo.audioInfo.audioBitrate) * videoInfo.duration / 8);
    } else {
        videoInfo.estimatedFileSize = videoInfo.fileSize;
    }
    
    return videoInfo;
}

- (void)initWithTrack:(AVAssetTrack *)videoTrack audioTrack:(AVAssetTrack *)audioTrack{
    
    self.videoSize = videoTrack.naturalSize;
    self.frameRate = videoTrack.nominalFrameRate;
    self.videoBitrate = videoTrack.estimatedDataRate;
    // 处理视频方向
//    CGSize preferredSize = CGSizeApplyAffineTransform(self.videoSize, videoTrack.preferredTransform);
//    self.preferredTransformSize = CGSizeMake(fabs(preferredSize.width), fabs(preferredSize.height));
    
    if (audioTrack) {
        
        self.audioInfo = [LTAudioInfo InstanceWithTrack:audioTrack];
    }
}

- (LTCompressionVideoInfo *)calculateCompressionParameters:(long long)targetFileSize {
    
    long long maxVideoLength = MIN(MAX(self.fileSize, self.estimatedFileSize), targetFileSize);
    
    // 计算目标大小（字节），取最大值的95%作为目标
    long long targetSize = (long long)(maxVideoLength * 0.95);
    
    // 计算总目标比特率（bits per second）
    // 公式：目标比特率 = (目标文件大小 * 8) / 视频时长
    float targetTotalBitrate = (targetSize * 8.0) / self.duration;
    
    LTAudioInfo *audioInfo = self.audioInfo;
    
    float targetAudioBitrate = audioInfo.audioBitrate;
    targetAudioBitrate = MIN(targetAudioBitrate, 128000);
    
//    if (audioInfo) {
//        float audioBitrate = audioInfo.audioBitrate;
//        // 原始音频占比
//        float audioPercent = audioBitrate/(audioBitrate+videoBitrate);
//        if (audioPercent > 0) {
//
//            targetAudioBitrate = targetTotalBitrate * audioPercent;
//            targetAudioBitrate = MIN(targetAudioBitrate, audioBitrate);
//            NSUInteger minAudioBitrate = audioInfo.channelLayoutTag==kAudioChannelLayoutTag_Mono?32000:48000;
//            targetAudioBitrate = MAX(targetAudioBitrate, minAudioBitrate);
//            targetAudioBitrate = MIN(targetAudioBitrate, 128000);
//        }
//    }
    
    // video
    float targetVideoBitrate = targetTotalBitrate - targetAudioBitrate;
    
//    // 限制最小视频比特率（500kbps）
//    if (targetVideoBitrate < 500000) {
//        targetVideoBitrate = 500000;
//    }
//
    
    float videoBitrate = self.videoBitrate;
    // 限制最大视频比特率（原始比特率的90%）
    targetVideoBitrate = MIN(targetVideoBitrate, videoBitrate * 0.9);
    
//    float videoCompressRatio = targetVideoBitrate/videoBitrate;
//
//    float videoSizePercent = sqrt(videoCompressRatio);
//    // 限制音频比特率范围（64kbps - 128kbps）
//    if (targetAudioBitrate > 128000) {
//        targetAudioBitrate = 128000;
//    }
//    if (targetAudioBitrate < 64000) {
//        targetAudioBitrate = 64000;
//    }
    
    // 计算目标帧率
    float targetFrameRate = MIN(self.frameRate, 30);
    
    
    // 计算目标分辨率
    CGSize targetVideoSize = self.videoSize;
    {
        long long targetPixels = targetVideoSize.width * targetVideoSize.height;
        
        float originBitsPerPixel = self.videoBitrate/(targetPixels * self.frameRate);
        LTLog(@"原bit per pixel=%@", @(originBitsPerPixel));
        float videoBitratePerFrame = targetVideoBitrate / targetFrameRate;
        // 根据目标比特率调整分辨率
        float bitratePerPixel= videoBitratePerFrame / targetPixels;
        LTLog(@"现bit per pixel=%@", @(bitratePerPixel));
        
        // 根据目标每像素比特数调整分辨率
        //    下面的表格是适用于 H.264 的 BPP 核心参考指南：
        //
        //    质量等级与应用场景    推荐 BPP 范围    具体说明与典型参数示例
        //    可接受的低质量    0.03 - 0.06    画面有明显压缩感，适用于对画质要求极低的场景。
        //    • 示例： 480p 分辨率，码率约 500-800 kbps。
        //    标准网络流媒体 (标清/高清)    0.06 - 0.12    最常用、最平衡的范围。在线视频平台（如早期YouTube、国内视频网站）的默认选择。在清晰度和带宽间取得最佳平衡。
        //    • 示例： 720p 分辨率，码率约 1500-2500 kbps。
        //    • 示例： 1080p 分辨率，码率约 3000-5000 kbps。
        //    高质量本地播放 (准高清/全高清)    0.12 - 0.25    画质优秀，细节保留较好，噪点控制得当。适用于个人视频存档、高质量游戏录制、蓝光转码。
        //    • 示例： 1080p 蓝光电影，码率通常在 8000-15000 kbps。
        //    • 示例： 2K/1440p 游戏录像，码率可能需 12000-20000 kbps。
        //    接近无损的专业级    0.25+    用于专业制作、母版或对画质有极致要求的场景。文件体积非常大，边际效益递减。
        //    • 示例： 4K 电影母带或高质量动画源，码率可达 30 Mbps 以上
        
        // 如果每像素比特率过低，降低分辨率
        
        if (bitratePerPixel < originBitsPerPixel) {
            // 计算缩放比例
            float scale = sqrt(bitratePerPixel / originBitsPerPixel);
            
            targetVideoSize.width = floor(targetVideoSize.width * scale / 2) * 2; // 确保宽度为偶数
            targetVideoSize.height = floor(targetVideoSize.height * scale / 2) * 2; // 确保高度为偶数
            
            long long targetPixels = targetVideoSize.width * targetVideoSize.height;
            float bitratePerPixel= videoBitratePerFrame / targetPixels;
            LTLog(@"调整后bit per pixel=%@", @(bitratePerPixel));
        }
    }
    
    LTCompressionVideoInfo *params = [[LTCompressionVideoInfo alloc] init];
    params.maxVideoLength = maxVideoLength;
    
    params.videoSize = targetVideoSize;
    params.maxFrameRate = targetFrameRate;
    params.videoBitrate = targetVideoBitrate;
    
    if (audioInfo) {
        
        LTAudioInfo *compressAudioInfo = [[LTAudioInfo alloc] init];
        compressAudioInfo.audioBitrate = targetAudioBitrate;
        compressAudioInfo.mChannelsPerFrame = audioInfo.mChannelsPerFrame;
        compressAudioInfo.mSampleRate = MIN(audioInfo.mSampleRate, 44100);
        
        if (compressAudioInfo.mChannelsPerFrame > 1) {
            compressAudioInfo.mChannelsPerFrame = 2;
            compressAudioInfo.channelLayoutTag = kAudioChannelLayoutTag_Stereo;
        }else{
            compressAudioInfo.mChannelsPerFrame = 1;
            compressAudioInfo.channelLayoutTag = kAudioChannelLayoutTag_Mono;
        }
        params.audioInfo = compressAudioInfo;
    }
    
    return params;
}


- (NSString *)description {

    return [NSString stringWithFormat:@"分辨率:%.1fx%.1f，视频比特率:%.1fkbps，帧率:%.1f，预估文件大小:%.3f 实际文件大小:%.3f\n%@",
            _videoSize.width, _videoSize.height,
            _videoBitrate/1000.0,
            _frameRate, _estimatedFileSize/1024.0/1024, _fileSize/1024.0/1024, _audioInfo.description];
}

@end
