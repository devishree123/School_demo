import 'package:flutter/material.dart';

import '../services/activity_log.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../theme.dart';

String _time(DateTime? t) {
  if (t == null) return '';
  final now = DateTime.now();
  final hm =
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  if (t.year == now.year && t.month == now.month && t.day == now.day) return hm;
  return '${t.day}/${t.month} $hm';
}

/// The list of conversations, with a button to start a new one. Used by both the teacher and parent apps.
class ChatInbox extends StatelessWidget {
  const ChatInbox({
    super.key,
    required this.schoolId,
    required this.threads,
    required this.contacts,
    required this.titleOf,
    required this.emptyText,
  });

  final String schoolId;
  final Stream<List<ChatThread>> threads;

  /// Who a new conversation can be started with.
  final Future<List<ChatContact>> Function() contacts;

  /// The other side's name for a conversation, e.g. "Parent of Aarav Sharma" or "Priya Nair".
  final String Function(ChatThread t) titleOf;
  final String emptyText;

  static ChatContact contactOf(ChatThread t, String label) => ChatContact(
    studentUid: t.studentUid,
    studentName: t.studentName,
    classId: t.classId,
    teacherUid: t.teacherUid,
    teacherName: t.teacherName,
    label: label,
  );

  void _open(BuildContext context, ChatContact c) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChatScreen(schoolId: schoolId, contact: c),
    ),
  );

  Future<void> _newMessage(BuildContext context) async {
    List<ChatContact> list;
    try {
      list = await contacts();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(AuthService.friendly(e))));
      }
      return;
    }
    if (!context.mounted) return;
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('There is nobody you can message yet.')),
      );
      return;
    }
    final picked = await showDialog<ChatContact>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('New message to'),
        children: [
          SizedBox(
            width: 420,
            height: list.length > 8 ? 420 : null,
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final c in list)
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(c.label),
                    onTap: () => Navigator.pop(ctx, c),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (picked != null && context.mounted) _open(context, picked);
  }

  @override
  Widget build(BuildContext context) {
    final me = AuthService.profile?.uid ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: () => _newMessage(context),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('New message'),
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<ChatThread>>(
          stream: threads,
          builder: (context, snap) {
            if (snap.hasError) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Could not load messages: ${AuthService.friendly(snap.error!)}',
                  ),
                ),
              );
            }
            if (!snap.hasData) {
              return const LinearProgressIndicator(minHeight: 2);
            }
            final list = snap.data!;
            if (list.isEmpty) {
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(emptyText),
                ),
              );
            }
            return Card(
              child: Column(
                children: [
                  for (final t in list)
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.teal.withValues(alpha: 0.12),
                        child: Text(
                          titleOf(t).isEmpty
                              ? '?'
                              : titleOf(t).characters.first.toUpperCase(),
                          style: const TextStyle(
                            color: AppColors.teal,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      title: Text(
                        titleOf(t),
                        style: TextStyle(
                          fontWeight: t.unreadFor(me)
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: AppColors.navy,
                        ),
                      ),
                      subtitle: Text(
                        '${t.lastBy == me ? 'You: ' : ''}${t.lastText}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _time(t.lastAt),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                          if (t.unreadFor(me)) ...[
                            const SizedBox(height: 4),
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                color: AppColors.danger,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      onTap: () => _open(context, contactOf(t, titleOf(t))),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// One conversation: messages and a box to write a new one.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.schoolId, required this.contact});
  final String schoolId;
  final ChatContact contact;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  bool _sending = false;
  int _seen = -1; // how many messages were there when we last marked the conversation read

  String get _me => AuthService.profile?.uid ?? '';

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ChatService.send(widget.schoolId, widget.contact, body);
      _text.clear();
      ActivityLog.log('Sent a message', detail: widget.contact.label);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(AuthService.friendly(e))));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Marks the conversation read when new messages from the other side arrive (only once it exists).
  void _markRead(List<ChatMessage> msgs) {
    if (msgs.length == _seen || msgs.isEmpty) return;
    _seen = msgs.length;
    final c = widget.contact;
    ChatService.markRead(
      widget.schoolId,
      ChatThread(
        id: c.threadId,
        studentUid: c.studentUid,
        studentName: c.studentName,
        classId: c.classId,
        teacherUid: c.teacherUid,
        teacherName: c.teacherName,
      ),
    ).catchError((_) {});
  }

  late final Stream<ChatThread?> _thread = ChatService.watchThread(
    widget.schoolId,
    widget.contact.threadId,
  );

  late final Stream<List<ChatMessage>> _messageStream =
      ChatService.watchMessages(widget.schoolId, widget.contact.threadId);

  Widget _messages() => StreamBuilder<List<ChatMessage>>(
    stream: _messageStream,
    builder: (context, snap) {
      if (snap.hasError) {
        return Center(
          child: Text(
            'Could not load messages: ${AuthService.friendly(snap.error!)}',
          ),
        );
      }
      if (!snap.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final msgs = snap.data!;
      _markRead(msgs);
      if (msgs.isEmpty) {
        return const Center(
          child: Text(
            'No messages yet. Write the first one below.',
            style: TextStyle(color: AppColors.muted),
          ),
        );
      }
      return ListView.builder(
        reverse: true,
        padding: const EdgeInsets.all(12),
        itemCount: msgs.length,
        itemBuilder: (context, i) {
          final m = msgs[msgs.length - 1 - i];
          final mine = m.from == _me;
          return Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 520),
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: mine
                    ? AppColors.teal.withValues(alpha: 0.14)
                    : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!mine)
                    Text(
                      switch (m.fromRole) {
                        'student' => '${m.fromName} (student)',
                        'parent' => '${m.fromName} (parent)',
                        _ => m.fromName,
                      },
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.teal,
                      ),
                    ),
                  SelectableText(
                    m.text,
                    style: const TextStyle(color: AppColors.navy),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _time(m.at),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.contact.label)),
      body: Column(
        children: [
          Expanded(
            // The conversation exists only after its first message; open the messages once it does.
            child: StreamBuilder<ChatThread?>(
              stream: _thread,
              builder: (context, t) {
                if (t.hasError) {
                  return Center(
                    child: Text(
                      'Could not open the conversation: ${AuthService.friendly(t.error!)}',
                    ),
                  );
                }
                if (!t.hasData &&
                    t.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (t.data == null) {
                  return const Center(
                    child: Text(
                      'No messages yet. Write the first one below.',
                      style: TextStyle(color: AppColors.muted),
                    ),
                  );
                }
                return _messages();
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'Write a message',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: _sending
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
