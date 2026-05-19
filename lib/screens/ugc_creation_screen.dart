import 'dart:async';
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