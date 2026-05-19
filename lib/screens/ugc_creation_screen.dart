import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_client.dart';
import '../models/event_enums.dart';
import '../providers/user_provider.dart';
import 'image_generation_screen.dart';

const _kContextMinLength = 50;
const _kSynopsisMinLength = 20;

const _kPrefTitle = 'ugc_draft_title';
const _kPrefSynopsis = 'ugc_draft_synopsis';
const _kPrefContext = 'ugc_draft_context';
const _kPrefContentId = 'ugc_draft_content_id';
const _kPrefCharacters = 'ugc_draft_characters';
const _kPrefRelationships = 'ugc_draft_relationships';
const _kPrefEvents = 'ugc_draft_events';
const _kPrefSaveSlotId = 'ugc_draft_save_slot_id';

class _VoiceSettings {
  String tone = '활발'; // 활발|냉정|다정|병약|차분|거침|고상|신비
  String ageGroup = '성인'; // 소년|청년|성인|노인
  double pitch = 0.0;   // -3 ~ +3
  double speed = 1.0;   // 0.85 ~ 1.15
}

class _CharacterInput {
  // Static fields
  String name;
  String personality;
  String speechStyle;
  String appearance;
  String face;
  String bodyType;
  String skinTone;
  String atmosphere;
  String hidden;
  String forbidden;
  String? imageUrl;
  String? characterId;
  // Behavioral fields
  String background;
  String goals;
  String plans;
  String tasks;
  String values;
  String restrictions;
  String desires;
  String trauma;
  // Audio
  final _VoiceSettings voiceSettings = _VoiceSettings();
  final Map<String, Map<String, dynamic>?> emotionBgmItems = {
    '희': null, '노': null, '애': null, '락': null,
  };

  _CharacterInput({
    this.name = '',
    this.personality = '',
    this.speechStyle = '',
    this.appearance = '',
    this.face = '',
    this.bodyType = '',
    this.skinTone = '',
    this.atmosphere = '',
    this.hidden = '',
    this.forbidden = '',
    this.imageUrl,
    this.characterId,
    this.background = '',
    this.goals = '',
    this.plans = '',
    this.tasks = '',
    this.values = '',
    this.restrictions = '',
    this.desires = '',
    this.trauma = '',
  });
}

class _RelationshipInput {
  String charA = '';
  String charB = '';
  int affection = 50;  // 호의 0-100
  int hostility = 0;   // 악의 0-100
  int trust = 0;       // 신뢰 0-100
  int fear = 0;        // 두려움 0-100
}

class _EventInput {
  String name = '';
  String description = '';
  String triggerHint = '';
  EventPriority priority = EventPriority.main;  // 0=긴급 1=메인 2=서브 3=일상
  List<String> requiredCharacters = [];
}