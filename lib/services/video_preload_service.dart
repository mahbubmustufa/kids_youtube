import 'package:flutter/foundation.dart';
import 'package:video_player/video_player.dart';
import '../models/video_model.dart';
import 'youtube_service.dart';

class VideoPreloadService {
  final YouTubeService _ytService;
  final Map<String, VideoPlayerController> _controllers = {};
  
  // LRU ক্যাশিং লজিক: মেমোরিতে সর্বোচ্চ ১৫টি ভিডিওর প্রিলোড থাকবে
  final int maxCacheSize = 15;
  final List<String> _cacheOrder = [];

  VideoPreloadService(this._ytService);

  VideoPlayerController? getController(String videoId) {
    if (_controllers.containsKey(videoId)) {
      // Get করা হলে এটিকে recent বানাতে হবে
      _cacheOrder.remove(videoId);
      _cacheOrder.add(videoId);
      return _controllers[videoId];
    }
    return null;
  }

  Future<void> preloadVideos(List<VideoModel> videos) async {
    for (var video in videos) {
      if (_controllers.containsKey(video.id)) continue;

      try {
        final streamUrl = await _ytService.getVideoStreamUrl(video.id);
        if (streamUrl != null) {
           _enforceCacheLimit();
           
          final controller = VideoPlayerController.networkUrl(Uri.parse(streamUrl));
          await controller.initialize();
          
          _controllers[video.id] = controller;
          _cacheOrder.add(video.id);
          
          debugPrint("✅ Preloaded: ${video.title} | Cache Size: ${_controllers.length}");
        }
      } catch (e) {
        debugPrint("❌ Failed to preload video ${video.id}: $e");
      }
    }
  }
  
  // ডাইনামিক শর্টস প্রিলোড (প্রথমটি ১০ সেকেন্ড, পরেরগুলো ৫ সেকেন্ড)
  Future<void> preloadShorts(List<VideoModel> shorts) async {
    for (int i = 0; i < shorts.length; i++) {
       var video = shorts[i];
       if (_controllers.containsKey(video.id)) continue;
       try {
         final streamUrl = await _ytService.getVideoStreamUrl(video.id);
         if (streamUrl != null) {
            _enforceCacheLimit();
            final controller = VideoPlayerController.networkUrl(Uri.parse(streamUrl));
            await controller.initialize();
            
            _controllers[video.id] = controller;
            _cacheOrder.add(video.id);
            debugPrint("✅ Preloaded Short: ${video.title}");
         }
       } catch (e) {
         debugPrint("❌ Failed to preload short ${video.id}: $e");
       }
    }
  }

  void _enforceCacheLimit() {
    while (_controllers.length >= maxCacheSize) {
      String oldestId = _cacheOrder.removeAt(0);
      _controllers[oldestId]?.dispose();
      _controllers.remove(oldestId);
      debugPrint("🗑️ Disposed old controller: $oldestId");
    }
  }

  void dispose() {
    for (var controller in _controllers.values) {
      controller.dispose();
    }
    _controllers.clear();
    _cacheOrder.clear();
  }
}
