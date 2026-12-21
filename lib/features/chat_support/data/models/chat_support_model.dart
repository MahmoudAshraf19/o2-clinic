import 'package:cloud_firestore/cloud_firestore.dart';

enum ChatSender { user, agent }

enum ChatMessageKind { text, image, video, voice, options, typing }

class ChatOption {
  final String title;
  final String subtitle;
  final String payload;

  const ChatOption({
    required this.title,
    required this.subtitle,
    required this.payload,
  });

  Map<String, dynamic> toMap() {
    return {'title': title, 'subtitle': subtitle, 'payload': payload};
  }

  factory ChatOption.fromMap(Map<String, dynamic> map) {
    return ChatOption(
      title: (map['title'] ?? '').toString(),
      subtitle: (map['subtitle'] ?? '').toString(),
      payload: (map['payload'] ?? '').toString(),
    );
  }
}

class ChatAttachment {
  final String url;
  final String? thumbUrl;
  final int? durationMs;
  final String? fileName;
  final int? sizeBytes;

  const ChatAttachment({
    required this.url,
    this.thumbUrl,
    this.durationMs,
    this.fileName,
    this.sizeBytes,
  });

  Map<String, dynamic> toMap() {
    return {
      'url': url,
      'thumbUrl': thumbUrl,
      'durationMs': durationMs,
      'fileName': fileName,
      'sizeBytes': sizeBytes,
    };
  }

  factory ChatAttachment.fromMap(Map<String, dynamic> map) {
    return ChatAttachment(
      url: (map['url'] ?? '').toString(),
      thumbUrl: map['thumbUrl']?.toString(),
      durationMs: (map['durationMs'] as num?)?.toInt(),
      fileName: map['fileName']?.toString(),
      sizeBytes: (map['sizeBytes'] as num?)?.toInt(),
    );
  }
}

class ChatReplyInfo {
  final String title;
  final String description;
  final String? imageUrl;

  const ChatReplyInfo({
    required this.title,
    required this.description,
    this.imageUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'imageUrl': imageUrl,
    };
  }

  factory ChatReplyInfo.fromMap(Map<String, dynamic> map) {
    return ChatReplyInfo(
      title: (map['title'] ?? '').toString(),
      description: (map['description'] ?? '').toString(),
      imageUrl: map['imageUrl']?.toString(),
    );
  }
}

class ChatMessage {
  final String id;
  final ChatSender sender;
  final ChatMessageKind kind;
  final String text;
  final DateTime createdAt;
  final ChatAttachment? attachment;
  final List<ChatOption> options;
  final ChatReplyInfo? replyTo;

  const ChatMessage({
    required this.id,
    required this.sender,
    required this.kind,
    required this.text,
    required this.createdAt,
    this.attachment,
    this.options = const [],
    this.replyTo,
  });

  bool get isUser => sender == ChatSender.user;
  bool get isAgent => sender == ChatSender.agent;
  bool get hasAttachment => attachment != null;
  bool get hasReply => replyTo != null;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sender': sender.name,
      'kind': kind.name,
      'text': text,
      'createdAt': Timestamp.fromDate(createdAt),
      'attachment': attachment?.toMap(),
      'attachmentType': hasAttachment ? kind.name : null,
      'attachmentUrl': attachment?.url,
      'attachmentThumbUrl': attachment?.thumbUrl,
      'attachmentDurationMs': attachment?.durationMs,
      'attachmentFileName': attachment?.fileName,
      'attachmentSizeBytes': attachment?.sizeBytes,
      'options': options.map((e) => e.toMap()).toList(),
      'replyTo': replyTo?.toMap(),
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    final createdAtValue = map['createdAt'];

    DateTime createdAt;
    if (createdAtValue is Timestamp) {
      createdAt = createdAtValue.toDate();
    } else if (createdAtValue is String) {
      createdAt = DateTime.tryParse(createdAtValue) ?? DateTime.now();
    } else {
      createdAt = DateTime.now();
    }

    final kindRaw = (map['kind'] ?? map['attachmentType'] ?? 'text').toString();
    final kind = switch (kindRaw) {
      'image' => ChatMessageKind.image,
      'video' => ChatMessageKind.video,
      'voice' => ChatMessageKind.voice,
      'options' => ChatMessageKind.options,
      'typing' => ChatMessageKind.typing,
      _ => ChatMessageKind.text,
    };

    ChatAttachment? attachment;
    final attachmentMap = map['attachment'];
    if (attachmentMap is Map<String, dynamic>) {
      attachment = ChatAttachment.fromMap(attachmentMap);
    } else if ((map['attachmentUrl'] ?? '').toString().isNotEmpty) {
      attachment = ChatAttachment(
        url: (map['attachmentUrl'] ?? '').toString(),
        thumbUrl: map['attachmentThumbUrl']?.toString(),
        durationMs: (map['attachmentDurationMs'] as num?)?.toInt(),
        fileName: map['attachmentFileName']?.toString(),
        sizeBytes: (map['attachmentSizeBytes'] as num?)?.toInt(),
      );
    }

    ChatReplyInfo? replyTo;
    final replyMap = map['replyTo'];
    if (replyMap is Map<String, dynamic>) {
      replyTo = ChatReplyInfo.fromMap(replyMap);
    }

    return ChatMessage(
      id: (map['id'] ?? '').toString(),
      sender: (map['sender'] ?? 'agent').toString() == 'user'
          ? ChatSender.user
          : ChatSender.agent,
      kind: kind,
      text: (map['text'] ?? '').toString(),
      createdAt: createdAt,
      attachment: attachment,
      options: (map['options'] as List? ?? [])
          .map((e) => ChatOption.fromMap(Map<String, dynamic>.from(e)))
          .toList(),
      replyTo: replyTo,
    );
  }
}

class SupportConversationSummary {
  final String uid;
  final String title;
  final String avatarPath;
  final String lastMessage;
  final String lastMessageKind;
  final DateTime? lastMessageAt;
  final int unreadCount;

  const SupportConversationSummary({
    required this.uid,
    required this.title,
    required this.avatarPath,
    required this.lastMessage,
    required this.lastMessageKind,
    required this.lastMessageAt,
    this.unreadCount = 0,
  });

  String get displayLastMessage {
    final trimmed = lastMessage.trim();
    if (trimmed.isNotEmpty) return trimmed;

    return switch (lastMessageKind) {
      'image' => '__ATTACHMENT_PHOTO__',
      'video' => '__ATTACHMENT_VIDEO__',
      'voice' => '__ATTACHMENT_VOICE__',
      'options' => '__ATTACHMENT_MESSAGE__',
      _ => '__TAP_TO_START__',
    };
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is num) return DateTime.fromMillisecondsSinceEpoch(value.toInt());
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  factory SupportConversationSummary.fromDoc(
    String uid,
    Map<String, dynamic>? data,
  ) {
    final lastMessageAt =
        _parseDate(data?['lastMessageAt']) ??
        _parseDate(data?['updatedAt']) ??
        _parseDate(data?['lastMessageTime']) ??
        _parseDate(data?['createdAt']);

    final rawUnread =
        data?['unreadByPatient'] ?? data?['unreadCount'] ?? data?['unread_count'];
    final unread = rawUnread is num
        ? rawUnread.toInt()
        : int.tryParse(rawUnread?.toString() ?? '') ?? 0;

    return SupportConversationSummary(
      uid: uid,
      title: (data?['title'] ?? 'O2 Clinic').toString(),
      avatarPath: (data?['avatarPath'] ?? 'assets/images/logos/logo.png')
          .toString(),
      lastMessage: (data?['lastMessage'] ?? data?['lastMessageText'] ?? '')
          .toString(),
      lastMessageKind: (data?['lastMessageKind'] ?? 'text').toString(),
      lastMessageAt: lastMessageAt,
      unreadCount: unread < 0 ? 0 : unread,
    );
  }
}
