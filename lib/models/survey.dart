import 'common_models.dart';

class Survey {
  const Survey({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.createdAt,
    required this.startsOn,
    required this.endsOn,
    required this.anonymous,
    required this.responseCount,
    required this.location,
    required this.contact,
    required this.media,
  });

  final String id;
  final String title;
  final String description;
  final String status;
  final String createdAt;
  final String startsOn;
  final String endsOn;
  final bool anonymous;
  final int responseCount;
  final LocationInfo location;
  final ContactInfo contact;
  final MediaAttribution media;

  factory Survey.fromJson(Map<String, dynamic> json) {
    const ctx = 'surveys';
    return Survey(
      id: JsonGuard.requireId(json, ctx),
      title: JsonGuard.requireString(json, 'title', ctx),
      description: JsonGuard.optionalString(json, 'description', ctx),
      status: JsonGuard.optionalString(json, 'status', ctx, fallback: 'active'),
      createdAt: JsonGuard.optionalString(json, 'created_at', ctx),
      startsOn: JsonGuard.optionalString(json, 'starts_on', ctx),
      endsOn: JsonGuard.optionalString(json, 'ends_on', ctx),
      anonymous: JsonGuard.optionalBool(json, 'anonymous', ctx, fallback: true),
      responseCount: JsonGuard.optionalInt(json, 'response_count', ctx),
      location: LocationInfo.fromJson(json['location']),
      contact: ContactInfo.fromJson(json['contact']),
      media: MediaAttribution.fromJson(json),
    );
  }
}

class SurveyQuestion {
  const SurveyQuestion({
    required this.id,
    required this.title,
    required this.description,
    required this.surveyId,
    required this.questionType,
    required this.minimum,
    required this.maximum,
    required this.requiredField,
    required this.labels,
    required this.media,
  });

  final String id;
  final String title;
  final String description;
  final String surveyId;
  final String questionType;
  final int minimum;
  final int maximum;
  final bool requiredField;
  final Map<String, String> labels;
  final MediaAttribution media;

  factory SurveyQuestion.fromJson(Map<String, dynamic> json) {
    const ctx = 'questions';
    final rawLabels = json['labels'];
    final parsedLabels = <String, String>{};
    if (rawLabels is Map) {
      rawLabels.forEach((k, v) {
        if (v != null) parsedLabels[k.toString()] = v.toString();
      });
    } else if (rawLabels != null) {
      throw const DataFormatException('ฟิลด์ "labels" ใน questions ผิดรูปแบบ');
    }

    final minVal = JsonGuard.optionalInt(json, 'minimum', ctx, fallback: 1);
    final maxVal = JsonGuard.optionalInt(json, 'maximum', ctx, fallback: 5);

    return SurveyQuestion(
      id: JsonGuard.requireId(json, ctx),
      title: JsonGuard.requireString(json, 'title', ctx),
      description: JsonGuard.optionalString(json, 'description', ctx),
      surveyId: JsonGuard.extractRelatedId(json, 'survey_id', 'surveys_id', ctx),
      questionType: JsonGuard.optionalString(json, 'question_type', ctx, fallback: 'rating'),
      minimum: minVal,
      maximum: maxVal >= minVal ? maxVal : minVal + 4,
      requiredField: JsonGuard.optionalBool(json, 'required', ctx, fallback: true),
      labels: parsedLabels,
      media: MediaAttribution.fromJson(json),
    );
  }
}

class SurveyResponseItem {
  const SurveyResponseItem({
    required this.id,
    required this.title,
    required this.description,
    required this.surveyId,
    required this.questionId,
    required this.rating,
    required this.comment,
    required this.submittedAt,
    required this.createdAt,
    required this.location,
    required this.media,
  });

  final String id;
  final String title;
  final String description;
  final String surveyId;
  final String questionId;
  final int rating;
  final String comment;
  final String submittedAt;
  final String createdAt;
  final LocationInfo location;
  final MediaAttribution media;

  factory SurveyResponseItem.fromJson(Map<String, dynamic> json) {
    const ctx = 'responses';
    return SurveyResponseItem(
      id: JsonGuard.requireId(json, ctx),
      title: JsonGuard.requireString(json, 'title', ctx),
      description: JsonGuard.optionalString(json, 'description', ctx),
      surveyId: JsonGuard.extractRelatedId(json, 'survey_id', 'surveys_id', ctx),
      questionId: JsonGuard.extractRelatedId(json, 'question_id', 'questions_id', ctx),
      rating: JsonGuard.optionalInt(json, 'rating', ctx),
      comment: JsonGuard.optionalString(json, 'comment', ctx),
      submittedAt: JsonGuard.optionalString(json, 'submitted_at', ctx),
      createdAt: JsonGuard.optionalString(json, 'created_at', ctx),
      location: LocationInfo.fromJson(json['location']),
      media: MediaAttribution.fromJson(json),
    );
  }
}
