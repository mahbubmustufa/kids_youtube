import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/video_model.dart';
import '../services/youtube_service.dart';
import '../services/video_preload_service.dart';

final youtubeServiceProvider = Provider<YouTubeService>((ref) {
  final service = YouTubeService(ref);
  ref.onDispose(() => service.dispose());
  return service;
});

final videoPreloadServiceProvider = Provider<VideoPreloadService>((ref) {
  final ytService = ref.read(youtubeServiceProvider);
  final service = VideoPreloadService(ytService);
  ref.onDispose(() => service.dispose());
  return service;
});

class HomeFeedState {
  final List<VideoModel> videos;
  final bool isLoading;
  final bool isFetchingMore;

  HomeFeedState({
    this.videos = const [],
    this.isLoading = true,
    this.isFetchingMore = false,
  });

  HomeFeedState copyWith({List<VideoModel>? videos, bool? isLoading, bool? isFetchingMore}) {
    return HomeFeedState(
      videos: videos ?? this.videos,
      isLoading: isLoading ?? this.isLoading,
      isFetchingMore: isFetchingMore ?? this.isFetchingMore,
    );
  }
}

class HomeFeedNotifier extends Notifier<HomeFeedState> {
  @override
  HomeFeedState build() {
    // To mimic the previous constructor behavior without breaking synchronous build
    Future.microtask(() => _initializeAndLoad());
    return HomeFeedState();
  }

  Future<void> _initializeAndLoad() async {
    state = state.copyWith(isLoading: true);
    final ytService = ref.read(youtubeServiceProvider);
    
    // ১. স্টার্টআপ ও ডেটা সোর্সিং (৫০টি আইডি মেমোরিতে)
    bool hasSubs = await ytService.initializeSubscriptions();
    if (hasSubs) {
      // ২. ইনস্ট্যান্ট লোড (প্রথম ব্যাচ)
      final initialBatch = await ytService.fetchNextBatch();
      state = state.copyWith(videos: initialBatch, isLoading: false);
      
      // ৩. সিরিয়াল প্রিলোড (ব্যাকগ্রাউন্ডে চলবে)
      ref.read(videoPreloadServiceProvider).preloadVideos(initialBatch);
    } else {
      state = state.copyWith(isLoading: false);
    }
  }

  Future<void> loadNextBatch() async {
    if (state.isFetchingMore) return;
    state = state.copyWith(isFetchingMore: true);
    
    final ytService = ref.read(youtubeServiceProvider);
    
    // ৪. ইনফিনিট স্ক্রল লজিক (The Loop) - পরের ব্যাচ
    final moreVideos = await ytService.fetchNextBatch();
    
    state = state.copyWith(
      videos: [...state.videos, ...moreVideos],
      isFetchingMore: false,
    );

    // আবার সিরিয়ালি প্রিলোড শুরু হবে নতুন ব্যাচের জন্য
    ref.read(videoPreloadServiceProvider).preloadVideos(moreVideos);
  }
}

final homeFeedProvider = NotifierProvider<HomeFeedNotifier, HomeFeedState>(() {
  return HomeFeedNotifier();
});

final shortsFeedProvider = FutureProvider<List<VideoModel>>((ref) async {
  final ytService = ref.read(youtubeServiceProvider);
  final shorts = await ytService.fetchShorts();
  
  if (shorts != null && shorts.isNotEmpty) {
     ref.read(videoPreloadServiceProvider).preloadShorts(shorts);
  }
  return shorts ?? [];
});
