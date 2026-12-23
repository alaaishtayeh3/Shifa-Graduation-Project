import 'json_helpers.dart';

/// The topics a forum post can belong to, in the order they are offered.
const forumCategories = [
  'tips',
  'medicines',
  'nutrition',
  'children',
  'chronic',
  'general',
];

/// Who wrote a post or comment. [name] is null if the account was deleted.
class ForumAuthor {
  const ForumAuthor({this.name, this.verified = false});

  factory ForumAuthor.fromJson(Object? json) {
    final map = json is Map<String, dynamic> ? json : const <String, dynamic>{};
    return ForumAuthor(
      name: asStringOrNull(map['name']),
      verified: map['verified'] == true,
    );
  }

  final String? name;

  /// True for pharmacy managers and administrators.
  final bool verified;
}

class ForumPost {
  const ForumPost({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.status,
    required this.author,
    this.videoUrl,
    this.reviewNote,
    this.createdAt,
    this.likeCount = 0,
    this.commentCount = 0,
    this.likedByMe = false,
    this.mine = false,
  });

  factory ForumPost.fromJson(Map<String, dynamic> json) => ForumPost(
    id: asInt(json['id']),
    title: asString(json['title']),
    body: asString(json['body']),
    category: asString(json['category'], 'general'),
    status: asString(json['status'], 'published'),
    author: ForumAuthor.fromJson(json['author']),
    videoUrl: asStringOrNull(json['videoUrl']),
    reviewNote: asStringOrNull(json['reviewNote']),
    createdAt: asDateTime(json['createdAt']),
    likeCount: asInt(json['likeCount']),
    commentCount: asInt(json['commentCount']),
    likedByMe: json['likedByMe'] == true,
    mine: json['mine'] == true,
  );

  final int id;
  final String title;
  final String body;
  final String category;

  /// pending, published, rejected or removed.
  final String status;
  final ForumAuthor author;
  final String? videoUrl;
  final String? reviewNote;
  final DateTime? createdAt;
  final int likeCount;
  final int commentCount;
  final bool likedByMe;

  /// Written by the signed-in reader.
  final bool mine;

  bool get isPublished => status == 'published';

  ForumPost copyWith({int? likeCount, bool? likedByMe, int? commentCount}) =>
      ForumPost(
        id: id,
        title: title,
        body: body,
        category: category,
        status: status,
        author: author,
        videoUrl: videoUrl,
        reviewNote: reviewNote,
        createdAt: createdAt,
        likeCount: likeCount ?? this.likeCount,
        commentCount: commentCount ?? this.commentCount,
        likedByMe: likedByMe ?? this.likedByMe,
        mine: mine,
      );

  /// The YouTube video id of [videoUrl], used for the thumbnail.
  String? get videoId {
    final id = Uri.tryParse(videoUrl ?? '')?.queryParameters['v'];
    return id != null && RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(id) ? id : null;
  }
}

/// One page of the public feed.
class ForumPage {
  const ForumPage({required this.posts, required this.hasMore});

  factory ForumPage.fromJson(Map<String, dynamic> json) => ForumPage(
    posts: asMapList(json['posts']).map(ForumPost.fromJson).toList(),
    hasMore: json['hasMore'] == true,
  );

  final List<ForumPost> posts;
  final bool hasMore;
}

class ForumComment {
  const ForumComment({
    required this.id,
    required this.body,
    required this.userId,
    required this.author,
    this.createdAt,
  });

  factory ForumComment.fromJson(Map<String, dynamic> json) => ForumComment(
    id: asInt(json['id']),
    body: asString(json['body']),
    userId: asInt(json['userId']),
    author: ForumAuthor.fromJson(json['author']),
    createdAt: asDateTime(json['createdAt']),
  );

  final int id;
  final String body;
  final int userId;
  final ForumAuthor author;
  final DateTime? createdAt;
}

/// A report about a post or comment, as the administrator sees it.
class ForumReport {
  const ForumReport({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.postId,
    required this.reason,
    required this.excerpt,
    required this.reporterName,
    this.createdAt,
  });

  factory ForumReport.fromJson(Map<String, dynamic> json) => ForumReport(
    id: asInt(json['id']),
    targetType: asString(json['targetType'], 'post'),
    targetId: asInt(json['targetId']),
    postId: asInt(json['postId']),
    reason: asString(json['reason']),
    excerpt: asString(json['excerpt']),
    reporterName: asString(json['reporterName']),
    createdAt: asDateTime(json['createdAt']),
  );

  final int id;

  /// post or comment.
  final String targetType;
  final int targetId;
  final int postId;
  final String reason;
  final String excerpt;
  final String reporterName;
  final DateTime? createdAt;

  bool get isComment => targetType == 'comment';
}

/// A suggested decision for a pending post. The administrator still decides.
class ModerationSuggestion {
  const ModerationSuggestion({
    required this.decision,
    required this.reason,
    required this.concerns,
    required this.flags,
    required this.ai,
    this.note,
  });

  factory ModerationSuggestion.fromJson(Map<String, dynamic> json) =>
      ModerationSuggestion(
        decision: '${json['decision'] ?? 'review'}',
        reason: json['reason'] is String ? json['reason'] as String : null,
        concerns: [
          for (final c in (json['concerns'] as List? ?? const [])) '$c',
        ],
        flags: [
          for (final f in (json['flags'] as List? ?? const []))
            if (f is Map) '${f['code']}',
        ],
        ai: json['ai'] == true,
        note: json['note'] is String ? json['note'] as String : null,
      );

  /// approve, review or reject.
  final String decision;

  /// The AI model's reason; null when only the rules ran.
  final String? reason;
  final List<String> concerns;

  /// Codes of the rule checks that matched.
  final List<String> flags;
  final bool ai;

  /// Why the AI did not answer: not_set_up, model_failed, model_refused, daily_limit.
  final String? note;
}
