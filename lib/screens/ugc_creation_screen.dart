import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/api_client.dart';
import '../core/ugc_pref_keys.dart';
import '../models/event_enums.dart';
import '../providers/user_provider.dart';
import 'image_generation_screen.dart';

const _kContextMinLength = 50;
const _kSynopsisMinLength = 20;
const _kContextGemThreshold = 5000;

const _kPrefTitle = kPrefUgcTitle;
const _kPrefSynopsis = kPrefUgcSynopsis;
const _kPrefContext = kPrefUgcContext;
const _kPrefContentId = kPrefUgcContentId;
const _kPrefCharacters = kPrefUgcCharacters;
const _kPrefRelationships = kPrefUgcRelationships;
const _kPrefEvents = kPrefUgcEvents;

class _VoiceSettings {
  String tone = '활발'; // 활발|냉정|다정|병약|차분|거침|고상|신비
  double pitch = 0.0;   // -3 ~ +3
  double speed = 1.0;   // 0.85 ~ 1.15
}

class _CharacterInput {
  // Static fields
  String name;
  String personality;
  String speechStyle;
  String gender;
  String ageGroup;
  String appearance;
  String face;
  String bodyType;
  String skinTone;
  String atmosphere;
  String hidden;
  String forbidden;
  String talent;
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
  String abilities;
  String trauma;
  // Audio
  final _VoiceSettings voiceSettings = _VoiceSettings();
  final Map<String, Map<String, dynamic>?> emotionBgmItems = {
    '희': null, '노': null, '애': null, '락': null,
  };
  // Multiplayer fields
  bool requiredAppearance = false;
  bool isPlayable = true;

  _CharacterInput({
    this.name = '',
    this.personality = '',
    this.speechStyle = '',
    this.gender = 'unknown',
    this.ageGroup = '성인',
    this.appearance = '',
    this.face = '',
    this.bodyType = '',
    this.skinTone = '',
    this.atmosphere = '',
    this.hidden = '',
    this.forbidden = '',
    this.talent = '',
    this.imageUrl,
    this.characterId,
    this.background = '',
    this.goals = '',
    this.plans = '',
    this.tasks = '',
    this.values = '',
    this.restrictions = '',
    this.desires = '',
    this.abilities = '',
    this.trauma = '',
  });
}