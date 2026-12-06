import 'dart:convert';

import 'package:flutter/services.dart';

enum StudyLanguage {
  swedish('sv', 'Swedish'),
  ukrainian('uk', 'Ukrainian'),
  indonesian('id', 'Indonesian');

  const StudyLanguage(this.code, this.label);

  final String code;
  final String label;
}

enum StudyLevel {
  beginner('Beginner'),
  advanced('Advanced');

  const StudyLevel(this.label);

  final String label;
}

class CardEntry {
  const CardEntry({
    required this.id,
    required this.word,
    required this.gloss,
    required this.example,
    required this.partOfSpeech,
    this.article,
    this.availableForStudy = true,
    this.level = StudyLevel.beginner,
    this.language = StudyLanguage.swedish,
    this.note,
  });

  factory CardEntry.fromJson(
    Map<String, Object?> json, {
    StudyLanguage language = StudyLanguage.swedish,
  }) => CardEntry(
    id: json['id'] as String,
    word: json['word'] as String,
    gloss: json['gloss'] as String,
    example: json['example'] as String,
    partOfSpeech: json['partOfSpeech'] as String,
    article: json['article'] as String?,
    availableForStudy: json['availableForStudy'] as bool? ?? true,
    level: StudyLevel.values.byName(json['level'] as String? ?? 'beginner'),
    language: language,
    note: json['note'] as String?,
  );

  final String id;
  final String word;
  final String gloss;
  final String example;
  final String partOfSpeech;
  final String? article;
  final bool availableForStudy;
  final StudyLevel level;
  final StudyLanguage language;
  final String? note;

  String get wordWithArticle => article == null ? word : '$article $word';
}

Future<List<CardEntry>> loadDeck([
  StudyLanguage language = StudyLanguage.swedish,
]) async {
  final file = language == StudyLanguage.swedish
      ? 'words.json'
      : 'words-${language.code}.json';
  final source = await rootBundle.loadString('assets/$file');
  final entries = jsonDecode(source) as List<Object?>;
  return List.unmodifiable(
    entries.map(
      (entry) =>
          CardEntry.fromJson(entry as Map<String, Object?>, language: language),
    ),
  );
}
