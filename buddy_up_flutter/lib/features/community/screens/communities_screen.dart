import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dio/dio.dart';
import '../../../core/api/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/gym.dart';
import '../../../data/models/messaging.dart';
import '../../gym/providers/gym_provider.dart';
import '../../messaging/providers/messaging_provider.dart';
import '../providers/community_provider.dart';
import '../../../shared/navigation/main_header.dart';

class CommunitiesScreen extends ConsumerStatefulWidget {
  const CommunitiesScreen({super.key});

  @override
  ConsumerState<CommunitiesScreen> createState() => _CommunitiesScreenState();
}

class _CommunitiesScreenState extends ConsumerState<CommunitiesScreen> {
  final _inviteCode = TextEditingController();

  @override
  void dispose() {
    _inviteCode.dispose();
    super.dispose();
  }

  Future<void> _showCreateSheet() async {
    final name = TextEditingController();
    final desc = TextEditingController();
    var isPublic = true;
    String? avatarUrl;
    var uploadingAvatar = false;
    var createStep = 0;
    final gymSearch = TextEditingController();
    var gymResults = <Gym>[];
    final selectedGyms = <String, String>{};
    var searchingGyms = false;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) => Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Create Community',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: (createStep + 1) / 3,
                      minHeight: 6,
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                      valueColor: const AlwaysStoppedAnimation(
                        BuddyColors.green,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Step ${createStep + 1} of 3: ${createStep == 0
                          ? 'Basics'
                          : createStep == 1
                          ? 'Link gyms'
                          : 'Review'}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (createStep == 0) ...[
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 28,
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            backgroundImage: (avatarUrl?.isNotEmpty ?? false)
                                ? NetworkImage(avatarUrl!)
                                : null,
                            child: (avatarUrl?.isEmpty ?? true)
                                ? const Icon(
                                    Icons.group,
                                    color: BuddyColors.green,
                                  )
                                : null,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: TextButton.icon(
                              onPressed: uploadingAvatar
                                  ? null
                                  : () async {
                                      final picked = await ImagePicker()
                                          .pickImage(
                                            source: ImageSource.gallery,
                                            imageQuality: 85,
                                            maxWidth: 1024,
                                          );
                                      if (picked == null) return;
                                      setSheetState(
                                        () => uploadingAvatar = true,
                                      );
                                      try {
                                        final dio = ref
                                            .read(apiClientProvider4)
                                            .dio;
                                        final form = FormData.fromMap({
                                          'file': await MultipartFile.fromFile(
                                            picked.path,
                                            filename: picked.name,
                                          ),
                                        });
                                        final res = await dio.post(
                                          '/messaging/upload/',
                                          data: form,
                                        );
                                        final url =
                                            (res.data['data']
                                                    as Map<
                                                      String,
                                                      dynamic
                                                    >)['url']
                                                as String;
                                        setSheetState(() => avatarUrl = url);
                                      } catch (_) {
                                        if (ctx.mounted) {
                                          ScaffoldMessenger.of(
                                            ctx,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Image upload failed',
                                              ),
                                            ),
                                          );
                                        }
                                      } finally {
                                        setSheetState(
                                          () => uploadingAvatar = false,
                                        );
                                      }
                                    },
                              icon: const Icon(
                                Icons.photo_camera_outlined,
                                size: 18,
                              ),
                              label: Text(
                                uploadingAvatar
                                    ? 'Uploading...'
                                    : (avatarUrl?.isNotEmpty ?? false)
                                    ? 'Change picture'
                                    : 'Add a community picture',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: name,
                        decoration: const InputDecoration(labelText: 'Name'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: desc,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Checkbox(
                            value: isPublic,
                            onChanged: (v) =>
                                setSheetState(() => isPublic = v ?? true),
                          ),
                          const Text('Public community'),
                        ],
                      ),
                    ],
                    if (createStep == 1) ...[
                      const Text(
                        'Link gyms',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Optional — link the gyms this community trains at.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: gymSearch,
                        decoration: InputDecoration(
                          labelText: 'Search gyms',
                          suffixIcon: IconButton(
                            key: const Key('community-gym-search-button'),
                            icon: searchingGyms
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.search),
                            onPressed: searchingGyms
                                ? null
                                : () async {
                                    setSheetState(() => searchingGyms = true);
                                    try {
                                      final q = gymSearch.text.trim();
                                      final raw = await ref
                                          .read(gymRepositoryProvider)
                                          .getGyms(query: q.isEmpty ? null : q);
                                      final data = raw is Map
                                          ? raw['data']
                                          : raw;
                                      final results = data is List
                                          ? data
                                                .whereType<Map>()
                                                .map(
                                                  (e) => Gym.fromJson(
                                                    Map<String, dynamic>.from(
                                                      e,
                                                    ),
                                                  ),
                                                )
                                                .toList()
                                          : <Gym>[];
                                      if (ctx.mounted) {
                                        setSheetState(
                                          () => gymResults = results,
                                        );
                                      }
                                    } catch (_) {
                                      if (ctx.mounted) {
                                        setSheetState(() => gymResults = []);
                                      }
                                    } finally {
                                      if (ctx.mounted) {
                                        setSheetState(
                                          () => searchingGyms = false,
                                        );
                                      }
                                    }
                                  },
                          ),
                        ),
                      ),
                      if (selectedGyms.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: selectedGyms.entries
                              .map(
                                (e) => Chip(
                                  label: Text(e.value),
                                  onDeleted: () => setSheetState(
                                    () => selectedGyms.remove(e.key),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: 8),
                      if (gymResults.isEmpty && !searchingGyms)
                        Text(
                          'Search to find gyms to link.',
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      for (final gym in gymResults)
                        CheckboxListTile(
                          key: Key('community-link-gym-${gym.id}'),
                          value: selectedGyms.containsKey(gym.id),
                          title: Text(gym.name),
                          subtitle: Text('@${gym.handle}'),
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (_) => setSheetState(() {
                            if (selectedGyms.containsKey(gym.id)) {
                              selectedGyms.remove(gym.id);
                            } else {
                              selectedGyms[gym.id] = gym.name;
                            }
                          }),
                        ),
                    ],
                    if (createStep == 2) ...[
                      const Text(
                        'Review',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        name.text.trim().isEmpty
                            ? 'Untitled community'
                            : name.text.trim(),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isPublic ? 'Public community' : 'Private community',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                      if (desc.text.trim().isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          desc.text.trim(),
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        selectedGyms.isEmpty
                            ? 'No gyms linked'
                            : 'Linked gyms: ${selectedGyms.values.join(', ')}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        if (createStep > 0) ...[
                          Expanded(
                            child: OutlinedButton(
                              key: const Key('community-create-back'),
                              onPressed: () =>
                                  setSheetState(() => createStep--),
                              child: const Text('Back'),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: FilledButton(
                            key: const Key('community-create-next'),
                            style: FilledButton.styleFrom(
                              backgroundColor: BuddyColors.green,
                              foregroundColor: Theme.of(
                                context,
                              ).colorScheme.surface,
                            ),
                            onPressed: () {
                              if (name.text.trim().isEmpty) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                    content: Text('Enter a community name'),
                                  ),
                                );
                                if (createStep > 0) {
                                  setSheetState(() => createStep = 0);
                                }
                                return;
                              }
                              if (createStep < 2) {
                                setSheetState(() => createStep++);
                                return;
                              }
                              Navigator.pop(ctx, true);
                            },
                            child: Text(createStep < 2 ? 'Continue' : 'Create'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    if (ok != true || !mounted) return;
    try {
      final created = await ref
          .read(communitiesListProvider.notifier)
          .create(
            name.text.trim(),
            description: desc.text.trim(),
            isPublic: isPublic,
            groupAvatarUrl: avatarUrl,
            gymIds: selectedGyms.keys,
          );
      if (created != null && mounted) {
        context.push('/communities/${created.id}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              apiErrorMessage(e, fallback: 'Could not create this community.'),
            ),
          ),
        );
      }
    }
  }

  Future<void> _showJoinSheet() async {
    _inviteCode.clear();
    final code = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Join by Invite Code',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _inviteCode,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Invite code'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: BuddyColors.green,
                  foregroundColor: Theme.of(context).colorScheme.surface,
                ),
                onPressed: () => Navigator.pop(ctx, _inviteCode.text.trim()),
                child: const Text('Join'),
              ),
            ),
          ],
        ),
      ),
    );
    if (code == null || code.isEmpty || !mounted) return;
    try {
      final joined = await ref
          .read(communitiesListProvider.notifier)
          .joinByCode(code);
      if (joined != null && mounted) context.push('/communities/${joined.id}');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Invalid invite code')));
      }
    }
  }

  Widget _communityCard(Conversation c) {
    final isManager =
        c.membershipRole == 'owner' || c.membershipRole == 'admin';
    final imageUrl = c.groupAvatarUrl.isNotEmpty
        ? c.groupAvatarUrl
        : c.coverUrl;
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: imageUrl.isNotEmpty
            ? ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  imageUrl,
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                ),
              )
            : Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.groups_outlined,
                  color: BuddyColors.green,
                ),
              ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                c.groupName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            if (isManager)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text(
                  c.membershipRole!.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 9,
                    color: BuddyColors.green,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          c.description.isEmpty ? '${c.memberCount} members' : c.description,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        onTap: () => context.push('/communities/${c.id}'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncState = ref.watch(communitiesListProvider);

    return Scaffold(
      appBar: MainAppBar(
        title: 'Communities',
        actions: [
          IconButton(
            icon: const Icon(Icons.link),
            tooltip: 'Join by invite code',
            onPressed: _showJoinSheet,
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Create community',
            onPressed: _showCreateSheet,
          ),
        ],
      ),
      body: asyncState.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: BuddyColors.green),
        ),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                size: 48,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                apiErrorMessage(e, fallback: 'Could not load communities.'),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () =>
                    ref.read(communitiesListProvider.notifier).refresh(),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (state) {
          final mine = state.mine;
          final discover = state.discover;
          return RefreshIndicator(
            onRefresh: () =>
                ref.read(communitiesListProvider.notifier).refresh(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'MY COMMUNITIES',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 10),
                if (mine.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                      child: Text(
                        'No communities yet — create one or join with a code',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  ...mine.map(_communityCard),
                if (discover.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    'DISCOVER',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...discover.map(_communityCard),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
