import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/youtube/v3.dart';
import 'package:flutter/foundation.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt_exp;
import '../models/video_model.dart';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/user_provider.dart';

class YouTubeService {
  final Ref ref;
  YouTubeService(this.ref);

  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: [YouTubeApi.youtubeReadonlyScope]);
  final yt_exp.YoutubeExplode _ytExplode = yt_exp.YoutubeExplode();

  List<String> _cachedChannelIds = [];
  int _currentBatchIndex = 0;
  final int batchSize = 10;

  Future<bool> initializeSubscriptions() async {
    try {
      final GoogleSignInAccount? user = await _googleSignIn.signIn();
      if (user == null) return false;
      ref.read(userProvider.notifier).setUser(user);
      var httpClient = (await _googleSignIn.authenticatedClient())!;
      var youtubeApi = YouTubeApi(httpClient);

      var subsResponse = await youtubeApi.subscriptions.list(
        ['snippet'],
        mine: true,
        maxResults: 50, // স্টার্টআপে ৫০টি সাবস্ক্রিপশন আইডি আনা
      );

      _cachedChannelIds = subsResponse.items
              ?.map((sub) => sub.snippet?.resourceId?.channelId)
              .whereType<String>()
              .toList() ?? [];
              
      _currentBatchIndex = 0;
      return _cachedChannelIds.isNotEmpty;
    } catch (e) {
      debugPrint("Error fetching subscriptions: $e");
      return false;
    }
  }

  Future<List<VideoModel>> fetchNextBatch() async {
    if (_cachedChannelIds.isEmpty) return [];
    if (_currentBatchIndex >= _cachedChannelIds.length) return []; 

    final GoogleSignInAccount? user = await _googleSignIn.signIn();
    if (user == null) return [];
    
    // Save current user state globally
    ref.read(userProvider.notifier).setUser(user);
    
    var httpClient = (await _googleSignIn.authenticatedClient())!;
    var youtubeApi = YouTubeApi(httpClient);

    int endIndex = _currentBatchIndex + batchSize;
    if (endIndex > _cachedChannelIds.length) endIndex = _cachedChannelIds.length;

    List<String> batchIds = _cachedChannelIds.sublist(_currentBatchIndex, endIndex);
    _currentBatchIndex = endIndex;

    List<VideoModel> batchVideos = [];

    for (var channelId in batchIds) {
      try {
        var activitiesResponse = await youtubeApi.activities.list(
          ['snippet', 'contentDetails'],
          channelId: channelId,
          maxResults: 3,
        );

        var uploads = activitiesResponse.items?.where(
          (item) => item.snippet?.type == 'upload'
        ) ?? [];

        for (var item in uploads) {
          batchVideos.add(VideoModel(
            id: item.contentDetails?.upload?.videoId ?? "",
            title: item.snippet?.title ?? "No Title",
            thumbnailUrl: item.snippet?.thumbnails?.high?.url ?? "",
            channelTitle: item.snippet?.channelTitle ?? "Unknown Channel",
          ));
        }
      } catch (e) {
        debugPrint("Error fetching activities for channel $channelId: $e");
      }
    }

    batchVideos.shuffle(); // মিক্স করা হলো
    return batchVideos;
  }

  Future<String?> getVideoStreamUrl(String videoId) async {
    try {
      var manifest = await _ytExplode.videos.streamsClient.getManifest(videoId);
      var streamInfo = manifest.muxed.withHighestBitrate();
      return streamInfo.url.toString();
    } catch (e) {
      debugPrint("Error extracting video stream for $videoId: $e");
      return null;
    }
  }

  void dispose() {
    _ytExplode.close();
  }

  // ISO 8601 Duration কে সেকেন্ডে রূপান্তর করার ফাংশন
  int _parseDuration(String duration) {
    final rel = RegExp(r'PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?');
    final match = rel.firstMatch(duration);
    if (match == null) return 0;

    final hours = int.parse(match.group(1) ?? '0');
    final minutes = int.parse(match.group(2) ?? '0');
    final seconds = int.parse(match.group(3) ?? '0');
    return hours * 3600 + minutes * 60 + seconds;
  }

  Future<List<VideoModel>?> fetchShorts() async {
    try {
      if (_cachedChannelIds.isEmpty) {
        debugPrint("fetchShorts: _cachedChannelIds is EMPTY! Waiting for HomeFeed to load subscriptions.");
        return [];
      }
      
      int attempts = 0;
      List<VideoModel> shorts = [];
      var httpClient = (await _googleSignIn.authenticatedClient())!;
      
      final user = await _googleSignIn.signIn();
      if (user != null) ref.read(userProvider.notifier).setUser(user);
      
      var youtubeApi = YouTubeApi(httpClient);

      while (shorts.isEmpty && attempts < 3) {
        attempts++;
        debugPrint("fetchShorts attempt $attempts...");
        
        List<String> randomIds = List.from(_cachedChannelIds)..shuffle();
        List<String> batchIds = randomIds.take(10).toList();
        
        List<VideoModel> allVideos = [];
        for (var channelId in batchIds) {
          try {
            var activitiesResponse = await youtubeApi.activities.list(
              ['snippet', 'contentDetails'],
              channelId: channelId,
              maxResults: 5,
            );

            var uploads = activitiesResponse.items?.where(
              (item) => item.snippet?.type == 'upload'
            ) ?? [];

            for (var item in uploads) {
              allVideos.add(VideoModel(
                id: item.contentDetails?.upload?.videoId ?? "",
                title: item.snippet?.title ?? "No Title",
                thumbnailUrl: item.snippet?.thumbnails?.high?.url ?? "",
                channelTitle: item.snippet?.channelTitle ?? "Unknown Channel",
              ));
            }
          } catch (e) {
            debugPrint("Error fetching short activities: $e");
          }
        }

        if (allVideos.isNotEmpty) {
          List<String> videoIds = allVideos.map((v) => v.id).take(50).toList();

          var videoDetails = await youtubeApi.videos.list(
            ['contentDetails', 'snippet'],
            id: videoIds,
          );

          for (var item in videoDetails.items ?? []) {
            String durationStr = item.contentDetails?.duration ?? "";
            int durationSeconds = _parseDuration(durationStr);
            String title = item.snippet?.title ?? "";
            String description = item.snippet?.description ?? "";

            if (durationSeconds <= 360 || title.toLowerCase().contains('#shorts') || description.toLowerCase().contains('#shorts')) {
              shorts.add(VideoModel(
                id: item.id!,
                title: title,
                thumbnailUrl: item.snippet?.thumbnails?.high?.url ?? "",
                channelTitle: item.snippet?.channelTitle ?? "",
              ));
            }
          }
        }
      }

      debugPrint("Filtered Shorts Found: ${shorts.length} after $attempts attempts");
      return shorts;
    } catch (e) {
      debugPrint("Error in fetchShorts: $e");
      return null;
    }
  }
}