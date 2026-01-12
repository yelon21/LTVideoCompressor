//
//  LTAudioInfo.m
//  VideoCompress
//
//  Created by 龙 on 10/26/24.
//

#import "LTAudioInfo.h"
NSString* FourCharCodeToString(FourCharCode code) ;

@implementation LTAudioInfo

+ (instancetype)InstanceWithURL:(NSURL *)audioUrl{
    
    AVAsset *asset = [AVAsset assetWithURL:audioUrl];
    
    // 获取音频轨道
    NSArray *audioTracks = [asset tracksWithMediaType:AVMediaTypeAudio];
    AVAssetTrack *audioTrack = audioTracks.firstObject;
    if (!audioTrack) {
        return nil;
    }
    return [self InstanceWithTrack:audioTrack];
}

+ (instancetype)InstanceWithTrack:(AVAssetTrack *)audioTrack{
    
    LTAudioInfo *info = [[LTAudioInfo alloc] init];
    
    [info initWithTrack:audioTrack];
    
    return info;
}

- (void)initWithTrack:(AVAssetTrack *)audioTrack{
    
    self.audioBitrate = audioTrack.estimatedDataRate;
    
    //    GetChannelLayoutFromTrack(audioTrack);
    NSArray* formatDescriptions = audioTrack.formatDescriptions;
    
    LTLog(@"formatDescriptions=%lu", formatDescriptions.count);
    
    //    for (NSUInteger i = 0; i < formatDescriptions.count; i++) {
    if (formatDescriptions.count==0) {
        return;
    }
    id formatDescription = formatDescriptions.firstObject;
    
    CMAudioFormatDescriptionRef audioFormatDesc = (__bridge CMAudioFormatDescriptionRef)formatDescription;
    
    // 获取通道布局 = NULL;
    size_t layoutSize = 0;
    const AudioChannelLayout* channelLayout = CMAudioFormatDescriptionGetChannelLayout(audioFormatDesc,
                                                                                       &layoutSize);
    
    if (channelLayout) {
        AudioChannelLayoutTag layoutTag = channelLayout->mChannelLayoutTag;
        UInt32 channelCount = channelLayout->mNumberChannelDescriptions;
        UInt32 mChannelBitmap = channelLayout->mChannelBitmap;
        
//        LTLog(@"通道布局标签: 0x%X", (unsigned int)layoutTag);
//        LTLog(@"通道描述数: %u", (unsigned int)channelCount);
//        LTLog(@"mChannelBitmap: %u", (unsigned int)mChannelBitmap);
        
        self.channelLayoutTag = layoutTag;
    }
    
    const AudioStreamBasicDescription* asbd = CMAudioFormatDescriptionGetStreamBasicDescription(audioFormatDesc);
    if (asbd) {
        
//        LTLog(@"  - 采样率: %.0f Hz", asbd->mSampleRate);
//        LTLog(@"  - 通道数: %u", (unsigned int)asbd->mChannelsPerFrame);
        
        self.mSampleRate = asbd->mSampleRate;
        self.mChannelsPerFrame = asbd->mChannelsPerFrame;
    }
    
    LTLog(@"---");
    //    }
}

-(NSDictionary *)audioReaderSettings{
    
    return @{
        AVFormatIDKey: @(kAudioFormatLinearPCM),
        AVSampleRateKey: @(self.mSampleRate),
        AVNumberOfChannelsKey: @(self.mChannelsPerFrame),
        AVLinearPCMBitDepthKey: @16,
        AVLinearPCMIsFloatKey: @NO,
        AVLinearPCMIsBigEndianKey: @NO,
        AVLinearPCMIsNonInterleaved: @NO
    };
}

-(NSDictionary *)audioCompressionSettings{
    
    // 配置音频写入设置
    AudioChannelLayout stereoChannelLayout = {
        .mChannelLayoutTag = self.channelLayoutTag,
        .mChannelBitmap = 0,
        .mNumberChannelDescriptions = 0
    };
    
    NSData *channelLayoutData = [NSData dataWithBytes:&stereoChannelLayout
                                               length:offsetof(AudioChannelLayout, mChannelDescriptions)];
    
    return @{
        AVFormatIDKey: @(kAudioFormatMPEG4AAC),
        AVSampleRateKey: @(self.mSampleRate),
        AVEncoderBitRateKey: @(self.audioBitrate),
        AVNumberOfChannelsKey: @(self.mChannelsPerFrame),
        AVChannelLayoutKey: channelLayoutData
    };
}


- (NSString *)description {

    return [NSString stringWithFormat:@"音频比特率:%.1fkbps，通道布局标签: 0x%X，采样率: %.0f Hz, 通道数: %u",
            _audioBitrate/1000.0, _channelLayoutTag, self.mSampleRate, self.mChannelsPerFrame];
}

@end

//NSString* FourCharCodeToString(FourCharCode code) {
//    char bytes[5] = {0};
//    bytes[0] = (code >> 24) & 0xFF;
//    bytes[1] = (code >> 16) & 0xFF;
//    bytes[2] = (code >> 8) & 0xFF;
//    bytes[3] = code & 0xFF;
//    bytes[4] = 0;
//    return [NSString stringWithCString:bytes encoding:NSASCIIStringEncoding] ?: @"未知";
//}

//void GetChannelLayoutFromTrack(AVAssetTrack* track) {
//    NSArray* formatDescriptions = track.formatDescriptions;
//    
//    for (id formatDescription in formatDescriptions) {
//        CMAudioFormatDescriptionRef audioFormatDesc = (__bridge CMAudioFormatDescriptionRef)formatDescription;
//        
//        // 获取通道布局
//        const AudioChannelLayout* channelLayout = NULL;
//        size_t layoutSize = 0;
//        
//        channelLayout = CMAudioFormatDescriptionGetChannelLayout(audioFormatDesc,
//                                                                  &layoutSize);
//        
//        if (channelLayout) {
//            AudioChannelLayoutTag layoutTag = channelLayout->mChannelLayoutTag;
//            UInt32 channelCount = channelLayout->mNumberChannelDescriptions;
//            
//            LTLog(@"通道布局标签: 0x%X", (unsigned int)layoutTag);
//            LTLog(@"通道描述数: %u", (unsigned int)channelCount);
//            
//            // 解析常见的通道布局
//            switch (layoutTag) {
//                case kAudioChannelLayoutTag_Mono:
//                    LTLog(@"通道布局: 单声道 (Mono)");
//                    break;
//                case kAudioChannelLayoutTag_Stereo:
//                    LTLog(@"通道布局: 立体声 (Stereo)");
//                    break;
//                case kAudioChannelLayoutTag_StereoHeadphones:
//                    LTLog(@"通道布局: 耳机立体声");
//                    break;
//                case kAudioChannelLayoutTag_MPEG_5_1_A:
//                    LTLog(@"通道布局: 5.1 环绕声 (MPEG)");
//                    break;
//                case kAudioChannelLayoutTag_MPEG_7_1_A:
//                    LTLog(@"通道布局: 7.1 环绕声 (MPEG)");
//                    break;
//                case kAudioChannelLayoutTag_AAC_5_1:
//                    LTLog(@"通道布局: 5.1 环绕声 (AAC)");
//                    break;
//                case kAudioChannelLayoutTag_AAC_7_1:
//                    LTLog(@"通道布局: 7.1 环绕声 (AAC)");
//                    break;
//                case kAudioChannelLayoutTag_AudioUnit_4:
//                    LTLog(@"通道布局: 四声道 (AudioUnit)");
//                    break;
//                case kAudioChannelLayoutTag_AudioUnit_5:
//                    LTLog(@"通道布局: 五声道 (AudioUnit)");
//                    break;
//                case kAudioChannelLayoutTag_AudioUnit_6:
//                    LTLog(@"通道布局: 六声道 (AudioUnit)");
//                    break;
//                case kAudioChannelLayoutTag_AudioUnit_8:
//                    LTLog(@"通道布局: 八声道 (AudioUnit)");
//                    break;
//                case kAudioChannelLayoutTag_DiscreteInOrder:
//                    LTLog(@"通道布局: 离散通道");
//                    break;
//                default:
//                    LTLog(@"通道布局: 其他 (标签: 0x%X)", (unsigned int)layoutTag);
//                    break;
//            }
//            
//            // 如果有详细的通道描述，打印每个通道的信息
//            if (channelCount > 0) {
//                LTLog(@"详细通道描述:");
//                for (UInt32 j = 0; j < channelCount; j++) {
//                    AudioChannelDescription channelDesc = channelLayout->mChannelDescriptions[j];
//                    NSString* channelLabel = @"未知";
//                    
//                    switch (channelDesc.mChannelLabel) {
//                        case kAudioChannelLabel_Left:
//                            channelLabel = @"左声道";
//                            break;
//                        case kAudioChannelLabel_Right:
//                            channelLabel = @"右声道";
//                            break;
//                        case kAudioChannelLabel_Center:
//                            channelLabel = @"中置声道";
//                            break;
//                        case kAudioChannelLabel_LFEScreen:
//                            channelLabel = @"低频效果声道 (LFE)";
//                            break;
//                        case kAudioChannelLabel_LeftSurround:
//                            channelLabel = @"左环绕声道";
//                            break;
//                        case kAudioChannelLabel_RightSurround:
//                            channelLabel = @"右环绕声道";
//                            break;
//                        case kAudioChannelLabel_LeftCenter:
//                            channelLabel = @"左中置声道";
//                            break;
//                        case kAudioChannelLabel_RightCenter:
//                            channelLabel = @"右中置声道";
//                            break;
//                        case kAudioChannelLabel_CenterSurround:
//                            channelLabel = @"中置环绕声道";
//                            break;
//                        case kAudioChannelLabel_LeftSurroundDirect:
//                            channelLabel = @"左直接环绕声道";
//                            break;
//                        case kAudioChannelLabel_RightSurroundDirect:
//                            channelLabel = @"右直接环绕声道";
//                            break;
//                        case kAudioChannelLabel_TopCenterSurround:
//                            channelLabel = @"顶部中置环绕声道";
//                            break;
//                        case kAudioChannelLabel_VerticalHeightLeft:
//                            channelLabel = @"垂直高度左声道";
//                            break;
//                        case kAudioChannelLabel_VerticalHeightRight:
//                            channelLabel = @"垂直高度右声道";
//                            break;
//                        case kAudioChannelLabel_TopBackLeft:
//                            channelLabel = @"后顶部左声道";
//                            break;
//                        case kAudioChannelLabel_TopBackRight:
//                            channelLabel = @"后顶部右声道";
//                            break;
//                        case kAudioChannelLabel_TopBackCenter:
//                            channelLabel = @"后顶部中置声道";
//                            break;
//                        default:
//                            channelLabel = [NSString stringWithFormat:@"标签: 0x%X",
//                                          (unsigned int)channelDesc.mChannelLabel];
//                            break;
//                    }
//                    
//                    LTLog(@"  - 通道 %u: %@", (unsigned int)(j + 1), channelLabel);
//                }
//            }
//        }
//    }
//}
