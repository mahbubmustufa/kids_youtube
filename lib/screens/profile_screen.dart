import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../providers/user_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // প্রোভাইডার থেকে ইউজারের ডাটা নেওয়া
    final user = ref.watch(userProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text("My Profile"),
        backgroundColor: Colors.red,
        elevation: 0,
      ),
      body: user == null
          ? const Center(child: Text("Please sign in first!"))
          : Column(
              children: [
                // ১. প্রোফাইল হেডার (ছবি ও নাম)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 30),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(30),
                      bottomRight: Radius.circular(30),
                    ),
                  ),
                  child: Column(
                    children: [
                      // প্রোফাইল পিকচার (Google থেকে আসা)
                      CircleAvatar(
                        radius: 50,
                        backgroundColor: Colors.white,
                        backgroundImage: NetworkImage(user.photoUrl ?? ""),
                        child: user.photoUrl == null
                            ? const Icon(Icons.person, size: 50)
                            : null,
                      ),
                      const SizedBox(height: 15),
                      // ইউজারের নাম
                      Text(
                        user.displayName ?? "Unknown User",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      // ইমেইল
                      Text(
                        user.email,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ২. অপশন লিস্ট (লগআউট বাটন)
                Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.logout, color: Colors.red),
                        title: const Text("Sign Out"),
                        onTap: () async {
                          await GoogleSignIn().signOut();
                          ref.read(userProvider.notifier).setUser(null);
                          if (context.mounted) {
                            Navigator.pop(context); // আগের স্ক্রিনে ফিরে যাওয়া
                          }
                        },
                      ),
                      const Divider(),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
