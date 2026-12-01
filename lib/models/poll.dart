import 'common_models.dart';

class CommunityPoll {
  const CommunityPoll({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.issueId,
    required this.options,
    required this.voteCounts,
    required this.closesOn,
    required this.createdAt,
    required this.location,
    required this.media,
  });

  final String id;
  final String title;
  final String description;
  final String status;
  final String issueId;
  final List<String> options;
  final List<int> voteCounts;
  final String closesOn;
  final String createdAt;
  final LocationInfo location;
  final MediaAttribution media;

  int get totalVotes => voteCounts.fold<int>(0, (sum, v) => sum + v);

  double ratioFor(int index) {
    if (index < 0 || index >= voteCounts.length || totalVotes <= 0) {
      return 0.0;
    }
    return voteCounts[index] / totalVotes;
  }

  int get leadingOptionIndex {
    if (voteCounts.isEmpty) return -1;
    var bestIdx = 0;
    for (var i = 1; i < voteCounts.length; i++) {
      if (voteCounts[i] > voteCounts[bestIdx]) bestIdx = i;
    }
    return bestIdx;
  }

  /// Note: seeded synthetic polls use `closes_on: "2026-11-30"` while keeping
  /// `status: "active"`. We treat a poll as closed only when `status == 'closed'`,
  /// while surfacing `closesOn` transparently so citizens can still test voting live.
  bool get isClosed => status.toLowerCase() == 'closed';

  factory CommunityPoll.fromJson(Map<String, dynamic> json) {
    const ctx = 'polls';
    final opts = JsonGuard.requireStringList(json, 'options', ctx);
    final counts = JsonGuard.requireIntList(json, 'vote_counts', ctx);
    if (opts.isEmpty || opts.length != counts.length) {
      throw const DataFormatException(
        'ข้อมูล options และ vote_counts ใน polls ไม่สอดคล้องกัน',
      );
    }
    return CommunityPoll(
      id: JsonGuard.requireId(json, ctx),
      title: JsonGuard.requireString(json, 'title', ctx),
      description: JsonGuard.optionalString(json, 'description', ctx),
      status: JsonGuard.optionalString(json, 'status', ctx, fallback: 'active'),
      issueId: JsonGuard.extractRelatedId(json, 'issue_id', 'issues_id', ctx),
      options: opts,
      voteCounts: counts,
      closesOn: JsonGuard.optionalString(json, 'closes_on', ctx),
      createdAt: JsonGuard.optionalString(json, 'created_at', ctx),
      location: LocationInfo.fromJson(json['location']),
      media: MediaAttribution.fromJson(json),
    );
  }
}
