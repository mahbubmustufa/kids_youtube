import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import '../models/video_model.dart';
import '../providers/youtube_provider.dart';

class VideoPlayerScreen extends ConsumerStatefulWidget {
  final VideoModel video;
  const VideoPlayerScreen({super.key, required this.video});

  @override
  ConsumerState<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends ConsumerState<VideoPlayerScreen> {
  ChewieController? _chewieController;
  VideoPlayerController? _videoPlayerController;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    final preloadService = ref.read(videoPreloadServiceProvider);
    
    // ১. প্রিলোড করা কন্ট্রোলার আছে কিনা চেক করা (Zero Buffering Bridge!)
    _videoPlayerController = preloadService.getController(widget.video.id);

    if (_videoPlayerController == null) {
      // যদি কেনো কারণে প্রিলোড না হয়ে থাকে, তাহলে ইনসট্যান্ট তৈরি করা
      final ytService = ref.read(youtubeServiceProvider);
      final streamUrl = await ytService.getVideoStreamUrl(widget.video.id);
      if (streamUrl != null) {
        _videoPlayerController = VideoPlayerController.networkUrl(Uri.parse(streamUrl));
        await _videoPlayerController!.initialize();
      }
    }

    if (_videoPlayerController != null && mounted) {
      _chewieController = ChewieController(
        videoPlayerController: _videoPlayerController!,
        autoPlay: true,
        looping: false,
        aspectRatio: _videoPlayerController!.value.aspectRatio,
        errorBuilder: (context, errorMessage) {
          return Center(
            child: Text(errorMessage, style: const TextStyle(color: Colors.white)),
          );
        },
      );
      setState(() {
        _isLoading = false;
      });
    } else {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _videoPlayerController?.pause(); // ভিডিও থেকে বের হলে অবশ্যই পজ করতে হবে
    _chewieController?.dispose();
    // আমরা videoPlayerController কে dispose করব না যদি এটি প্রিলোড সার্ভিসে থাকে!
    // LRU ক্যাশ এটি অটোমেটিক রিমুভ করবে যখন মেমোরি ফুল হবে। 
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black),
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator(color: Colors.red)
            : _chewieController != null
                ? Chewie(controller: _chewieController!)
                : const Text("Failed to load video", style: TextStyle(color: Colors.white)),
      ),
    );
  }
}