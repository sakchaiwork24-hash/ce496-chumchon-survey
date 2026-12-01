import 'common_models.dart';

class SurveyResult {
  const SurveyResult({
    required this.id,
    required this.title,
    required this.description,
    required this.surveyId,
    required this.totalResponses,
    required this.averageRating,
    required this.scaleMaximum,
    required this.generatedAt,
    required this.aggregationScope,
    required this.location,
    required this.media,
  });

  final String id;
  final String title;
  final String description;
  final String surveyId;
  final int totalResponses;
  final double averageRating;
  final int scaleMaximum;
  final String generatedAt;
  final String aggregationScope;
  final LocationInfo location;
  final MediaAttribution media;

  double get normalizedRatio {
    if (scaleMaximum <= 0) return 0.0;
    return (averageRating / scaleMaximum).clamp(0.0, 1.0);
  }

  factory SurveyResult.fromJson(Map<String, dynamic> json) {
    const ctx = 'results';
    final scaleMax = JsonGuard.optionalInt(json, 'scale_maximum', ctx, fallback: 5);
    return SurveyResult(
      id: JsonGuard.requireId(json, ctx),
      title: JsonGuard.requireString(json, 'title', ctx),
      description: JsonGuard.optionalString(json, 'description', ctx),
      surveyId: JsonGuard.extractRelatedId(json, 'survey_id', 'surveys_id', ctx),
      totalResponses: JsonGuard.optionalInt(json, 'total_responses', ctx),
      averageRating: JsonGuard.optionalDouble(json, 'average_rating', ctx),
      scaleMaximum: scaleMax > 0 ? scaleMax : 5,
      generatedAt: JsonGuard.optionalString(json, 'generated_at', ctx),
      aggregationScope: JsonGuard.optionalString(json, 'aggregation_scope', ctx),
      location: LocationInfo.fromJson(json['location']),
      media: MediaAttribution.fromJson(json),
    );
  }
}
