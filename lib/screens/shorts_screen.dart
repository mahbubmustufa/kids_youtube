import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import '../models/video_model.dart';
import '../providers/youtube_provider.dart';

class ShortsScreen extends ConsumerStatefulWidget {
  const ShortsScreen({super.key});

  @override
  ConsumerState<ShortsScreen> createState() => _ShortsScreenState();
}

class _ShortsScreenState extends ConsumerState<ShortsScreen> {
  final PageController _pageController = PageController();

  @override
  Widget build(BuildContext context) {
    final shortsFuture = ref.watch(shortsFeedProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      body: shortsFuture.when(
        loading: () => const Center(child: CircularProgressIndicator(color: Colors.red)),
        error: (err, stack) => Center(child: Text("Error: $err", style: const TextStyle(color: Colors.white))),
        data: (shorts) {
          if (shorts.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text("No Shorts Found", style: TextStyle(color: Colors.white)),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () => ref.invalidate(shortsFeedProvider),
                    child: const Text("Retry"),
                  )
                ],
              ),
            );
          }

          return PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: shorts.length,
            itemBuilder: (context, index) {
              // এখানে নতুন কাস্টম ShortsPlayerItem তৈরি করা হয়েছে যা প্রিলোড কন্ট্রোলার টানবে
              return ShortsPlayerItem(video: shorts[index]);
            },
          );
        },
      ),
    );
  }
}

class ShortsPlayerItem extends ConsumerStatefulWidget {
  final VideoModel video;
  const ShortsPlayerItem({super.key, required this.video});

  @override
  ConsumerState<ShortsPlayerItem> createState() => _ShortsPlayerItemState();
}

class _ShortsPlayerItemState extends ConsumerState<ShortsPlayerItem> {
  VideoPlayerController? _controller;
  bool _isPlaying = false;
  bool _isInit = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    final preloadService = ref.read(videoPreloadServiceProvider);
    
    // ১. প্রিলোড করা কন্ট্রোলার রিসিভ করা (Shorts Zero Buffering Bridge!)
    _controller = preloadService.getController(widget.video.id);

    if (_controller == null) {
      final ytService = ref.read(youtubeServiceProvider);
      final streamUrl = await ytService.getVideoStreamUrl(widget.video.id);
      if (streamUrl != null && mounted) {
        _controller = VideoPlayerController.networkUrl(Uri.parse(streamUrl));
        try {
          await _controller!.initialize();
        } catch (e) {
          if (mounted) setState(() => _hasError = true);
        }
      } else {
         if (mounted) setState(() => _hasError = true);
      }
    }

    if (mounted && _controller != null && !_hasError) {
      await _controller!.setLooping(true);
      await _controller!.play();
      setState(() {
        _isInit = true;
        _isPlaying = true;
      });
    }
  }

  @override
  void dispose() {
    _controller?.pause();
    // _controller.dispose() কল করা যাবে না, কারণ LRU Garbage Collector এটিকে হ্যান্ডেল করবে!
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        if (_controller == null) return;
        if (_isPlaying) {
          _controller!.pause();
        } else {
          _controller!.play();
        }
        setState(() {
          _isPlaying = !_isPlaying;
        });
      },
      child: Stack(
        children: [
          Positioned.fill(
            child: Center(
              child: _hasError 
                  ? const Text("Stream Error: Failed to extract YouTube link.", style: TextStyle(color: Colors.red))
                  : _isInit && _controller != null
                      ? AspectRatio(
                          aspectRatio: _controller!.value.aspectRatio, // 9:16 aspect ratio
                          child: VideoPlayer(_controller!),
                        )
                      : const CircularProgressIndicator(color: Colors.red),
            ),
          ),
          
          if (_isInit && !_isPlaying && !_hasError)
            const Center(
              child: Icon(Icons.play_arrow, color: Colors.white, size: 80),
            ),

          Positioned(
            bottom: 60,
            left: 10,
            right: 70,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: Colors.white24,
                      radius: 16,
                      child: Text(widget.video.channelTitle.isNotEmpty ? widget.video.channelTitle[0] : "C"),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      "@${widget.video.channelTitle}",
                      style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  widget.video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 60,
            right: 10,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildVerticalIcon(Icons.thumb_up_outlined, "Like"),
                const SizedBox(height: 20),
                _buildVerticalIcon(Icons.comment_outlined, "Comment"),
                const SizedBox(height: 20),
                _buildVerticalIcon(Icons.share_outlined, "Share"),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVerticalIcon(IconData icon, String label) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 28),
        Text(label, style: const TextStyle(color: Colors.white, fontSize: 12)),
      ],
    );
  }
}