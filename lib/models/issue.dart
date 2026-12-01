import 'common_models.dart';

class CommunityIssue {
  const CommunityIssue({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.priority,
    required this.voteCount,
    required this.surveyId,
    required this.createdAt,
    required this.location,
    required this.contact,
    required this.media,
  });

  final String id;
  final String title;
  final String description;
  final String status; // proposed | reviewing | approved
  final String priority; // high | medium | low
  final int voteCount;
  final String surveyId;
  final String createdAt;
  final LocationInfo location;
  final ContactInfo contact;
  final MediaAttribution media;

  int get priorityRank {
    switch (priority.toLowerCase()) {
      case 'high':
        return 3;
      case 'medium':
        return 2;
      case 'low':
        return 1;
      default:
        return 0;
    }
  }

  String get priorityLabelTh {
    switch (priority.toLowerCase()) {
      case 'high':
        return 'เร่งด่วนสูง';
      case 'medium':
        return 'ปานกลาง';
      case 'low':
        return 'ทั่วไป';
      default:
        return priority;
    }
  }

  String get statusLabelTh {
    switch (status.toLowerCase()) {
      case 'proposed':
        return 'เสนอเรื่อง';
      case 'reviewing':
        return 'กำลังพิจารณา';
      case 'approved':
        return 'อนุมัติแล้ว';
      default:
        return status;
    }
  }

  factory CommunityIssue.fromJson(Map<String, dynamic> json) {
    const ctx = 'issues';
    return CommunityIssue(
      id: JsonGuard.requireId(json, ctx),
      title: JsonGuard.requireString(json, 'title', ctx),
      description: JsonGuard.optionalString(json, 'description', ctx),
      status: JsonGuard.optionalString(json, 'status', ctx, fallback: 'proposed'),
      priority: JsonGuard.optionalString(json, 'priority', ctx, fallback: 'medium'),
      voteCount: JsonGuard.optionalInt(json, 'vote_count', ctx),
      surveyId: JsonGuard.extractRelatedId(json, 'survey_id', 'surveys_id', ctx),
      createdAt: JsonGuard.optionalString(json, 'created_at', ctx),
      location: LocationInfo.fromJson(json['location']),
      contact: ContactInfo.fromJson(json['contact']),
      media: MediaAttribution.fromJson(json),
    );
  }
}
