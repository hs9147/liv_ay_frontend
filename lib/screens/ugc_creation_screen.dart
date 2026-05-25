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