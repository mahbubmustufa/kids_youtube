import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/youtube_provider.dart';
import '../widgets/video_card.dart';
import '../screens/profile_screen.dart';
import '../providers/user_provider.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    
    // maxScroll > 0 নিশ্চিত করে যে লিস্টটি নূন্যতম স্ক্রিনের চেয়ে বড়, অর্থাৎ ইনফিনিট লুপে পড়বে না!
    if (maxScroll > 0 && currentScroll >= maxScroll - 200) {
      ref.read(homeFeedProvider.notifier).loadNextBatch();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Riverpod এর homeFeedProvider কে ওয়াচ করা
    final feedState = ref.watch(homeFeedProvider);
    final user = ref.watch(userProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Subscription Feed"),
        backgroundColor: Colors.red,
        actions: [
          IconButton(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfileScreen()),
              );
            },
            icon: CircleAvatar(
              radius: 16,
              backgroundColor: Colors.white24,
              backgroundImage: user?.photoUrl != null ? NetworkImage(user!.photoUrl!) : null,
              child: user?.photoUrl == null ? const Icon(Icons.person, color: Colors.white, size: 20) : null,
            ),
          ),
        ],
      ),
      body: feedState.isLoading && feedState.videos.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : feedState.videos.isEmpty
              ? const Center(child: Text("No videos found!"))
              : RefreshIndicator(
                  onRefresh: () async {
                    // Pull to refresh এ আপাতত নতুন করে loadNextBatch করা হচ্ছে
                    ref.read(homeFeedProvider.notifier).loadNextBatch();
                  },
                  color: Colors.red,
                  child: ListView.builder(
                    controller: _scrollController,
                    itemCount: feedState.videos.length + (feedState.isFetchingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      // লিস্টের একদম শেষে একটি ছোট লোডিং চাকা দেখাবে যখন নতুন ব্যাচ লোড হচ্ছে
                      if (index == feedState.videos.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16.0),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }
                      return VideoCard(video: feedState.videos[index]);
                    },
                  ),
                ),
    );
  }
}
