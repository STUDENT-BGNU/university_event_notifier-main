import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:university_event_notifier/models/chat_request.dart';
import 'package:university_event_notifier/models/event_request.dart';
import 'package:university_event_notifier/models/feedback_request.dart';
import 'package:university_event_notifier/services/domain_api_service.dart';
import 'package:university_event_notifier/models/chat_message.dart';
import 'package:university_event_notifier/models/participation_request.dart';
import 'package:uuid/uuid.dart';

class AdminService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _eventRequestsKey = 'local_event_requests';
  static const String _chatRequestsKey = 'local_chat_requests';
  static const String _chatMessagesKey = 'local_chat_messages';
  static const String _participationRequestsKey = 'local_participation_requests';

  static final _localUpdateSignals = StreamController<void>.broadcast();
  
  static String _normalizeMessage(String msg) {
    // Aggressive normalization: lowercase and remove all non-alphanumeric characters
    return msg.toLowerCase().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
  }

  // ===== HELPER: CHAT ID =====
  static String getChatId(String user1, String user2) {
    List<String> ids = [user1.trim().toLowerCase(), user2.trim().toLowerCase()];
    ids.sort();
    return ids.join('_');
  }

  // ===== EVENT REQUESTS =====

  static Future<void> submitEventRequest(EventRequest request) async {
    final uniqueId = request.id.isEmpty ? const Uuid().v4() : request.id;
    final normalizedEmail = request.userEmail.trim().toLowerCase();
    
    final requestWithId = EventRequest(
      id: uniqueId,
      userEmail: normalizedEmail,
      userName: request.userName,
      department: request.department,
      registrationNumber: request.registrationNumber,
      mobileNumber: request.mobileNumber,
      message: request.message,
      status: request.status,
      timestamp: request.timestamp,
      isRead: false,
    );

    await saveEventRequestToLocal(requestWithId);
    _firestore.collection('event_requests').doc(uniqueId).set(requestWithId.toFirestore());
    await DomainApiService.syncEventRequest(requestWithId.toMap());
  }

  static Future<void> saveEventRequestToLocal(EventRequest request) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> locals = prefs.getStringList(_eventRequestsKey) ?? [];
    int existingIndex = -1;
    final normalizedEmail = request.userEmail.trim().toLowerCase();
    final normMsg = _normalizeMessage(request.message);

    // Filter out ANY existing local records that match this composite key
    bool alreadyExists = false;
    List<String> updatedLocals = [];
    
    for (var l in locals) {
        var map = json.decode(l);
        final localEmail = (map['userEmail'] ?? '').toString().trim().toLowerCase();
        final localMsg = _normalizeMessage((map['message'] ?? '').toString());
        
        if (map['id'] == request.id || (localEmail == normalizedEmail && localMsg == normMsg)) {
            // Check if what we're about to save is already there to avoid recursion
            if (map['status']?.toString().toLowerCase() == request.status.toLowerCase()) {
               alreadyExists = true;
            }
            continue; // Don't add to updatedLocals, we'll add the new definitive one at the end
        }
        updatedLocals.add(l);
    }
    
    // If it already existed with the SAME status, don't bother re-saving/signaling
    if (alreadyExists && locals.length == updatedLocals.length + 1) return;

    updatedLocals.add(json.encode(request.toMap()));
    await prefs.setStringList(_eventRequestsKey, updatedLocals);
    _localUpdateSignals.add(null);
  }

  static Future<List<EventRequest>> getLocalEventRequests() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> locals = prefs.getStringList(_eventRequestsKey) ?? [];
    return locals.map((e) => EventRequest.fromJson(json.decode(e) as Map<String, dynamic>)).toList();
  }

  static Stream<List<EventRequest>> getMergedEventRequests({String? userEmail}) {
    final String? filter = userEmail?.trim().toLowerCase();
    final controller = StreamController<List<EventRequest>>.broadcast();
    List<EventRequest> fsList = [];
    List<EventRequest> localList = [];
    List<EventRequest> domainList = [];

    void emitMerged() {
      if (controller.isClosed) return;
      List<EventRequest> all = [...localList, ...fsList, ...domainList];
      if (filter != null) {
        all = all.where((r) => r.userEmail.trim().toLowerCase() == filter).toList();
      }
      
      // Group by composite key (Email + Extreme Normalized Message)
      Map<String, List<EventRequest>> byCombinedKey = {};
      for (var r in all) {
          final key = "${r.userEmail.trim().toLowerCase()}_${_normalizeMessage(r.message)}";
          if (!byCombinedKey.containsKey(key)) byCombinedKey[key] = [];
          byCombinedKey[key]!.add(r);
      }
      
      List<EventRequest> winners = [];
      byCombinedKey.forEach((key, list) {
          // Priority: Accepted/Approved > Rejected > Pending
          var winner = list.firstWhere(
            (r) => ['approved', 'accepted'].contains(r.status.toLowerCase()),
            orElse: () => list.firstWhere(
              (r) => r.status.toLowerCase() == 'rejected',
              orElse: () {
                // If multiple are pending, take the latest
                list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
                return list.first;
              },
            ),
          );
          
          // Persistence: ONLY update local if we found a DEFINITIVE status that local doesn't have yet
          final normMsg = _normalizeMessage(winner.message);
          final localMatches = localList.where((l) => 
            l.userEmail.trim().toLowerCase() == winner.userEmail.trim().toLowerCase() && 
            _normalizeMessage(l.message) == normMsg
          ).toList();

          bool needsUpdate = false;
          final winLower = winner.status.toLowerCase();
          if (winLower != 'pending') {
             if (localMatches.isEmpty) {
               needsUpdate = true;
             } else if (localMatches.any((l) => l.status.toLowerCase() == 'pending')) {
               needsUpdate = true;
             }
          }

          if (needsUpdate) {
             saveEventRequestToLocal(winner);
          }
          winners.add(winner);
      });
      
      winners.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      controller.add(winners);
    }

    getLocalEventRequests().then((list) { localList = list; emitMerged(); });
    final localSub = _localUpdateSignals.stream.listen((_) async { localList = await getLocalEventRequests(); emitMerged(); });
    
    Query fsQuery = _firestore.collection('event_requests');
    if (filter != null) fsQuery = fsQuery.where('userEmail', isEqualTo: filter);

    final fsSub = fsQuery.snapshots().listen((snap) {
      fsList = snap.docs.map((d) => EventRequest.fromFirestore(d)).toList();
      emitMerged();
    });
    Future<void> updateDomain() async {
        try { domainList = await DomainApiService.fetchEventRequests(); emitMerged(); } catch(e) {}
    }
    updateDomain();
    final timer = Timer.periodic(const Duration(seconds: 10), (_) => updateDomain());
    controller.onCancel = () { localSub.cancel(); fsSub.cancel(); timer.cancel(); };
    return controller.stream;
  }

  static Future<void> updateEventRequestStatus(String requestId, String status) async {
    await _firestore.collection('event_requests').doc(requestId).update({'status': status});
    // Update Local
    final prefs = await SharedPreferences.getInstance();
    List<String> locals = prefs.getStringList(_eventRequestsKey) ?? [];
    List<String> updated = [];
    for (var l in locals) {
        var map = json.decode(l);
        if (map['id'] == requestId) map['status'] = status;
        updated.add(json.encode(map));
    }
    await prefs.setStringList(_eventRequestsKey, updated);
    _localUpdateSignals.add(null);
  }

  // ===== CHAT REQUESTS =====

  static Future<String> submitChatRequest(ChatRequest request) async {
    final uniqueId = request.id.isEmpty ? const Uuid().v4() : request.id;
    final normalizedEmail = request.userEmail.trim().toLowerCase();
    
    final requestWithId = ChatRequest(
      id: uniqueId,
      userEmail: normalizedEmail,
      userName: request.userName,
      department: request.department,
      mobileNumber: request.mobileNumber,
      session: request.session, // Crucial: use session as per model
      status: request.status,
      timestamp: request.timestamp,
      isRead: false,
    );
    await saveChatRequestToLocal(requestWithId);
    _firestore.collection('chat_requests').doc(uniqueId).set(requestWithId.toFirestore());
    await DomainApiService.syncChatRequest(requestWithId.toMap());
    return uniqueId;
  }

  static Future<void> saveChatRequestToLocal(ChatRequest request) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> locals = prefs.getStringList(_chatRequestsKey) ?? [];
    int existingIndex = -1;
    for (int i = 0; i < locals.length; i++) {
        var map = json.decode(locals[i]);
        if (map['id'] == request.id || map['userEmail'] == request.userEmail) { existingIndex = i; break; }
    }
    if (existingIndex != -1) locals[existingIndex] = json.encode(request.toMap());
    else locals.add(json.encode(request.toMap()));
    await prefs.setStringList(_chatRequestsKey, locals);
    _localUpdateSignals.add(null);
  }

  static Future<List<ChatRequest>> getLocalChatRequests() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> locals = prefs.getStringList(_chatRequestsKey) ?? [];
    return locals.map((e) => ChatRequest.fromJson(json.decode(e) as Map<String, dynamic>)).toList();
  }

  static Stream<List<ChatRequest>> getMergedChatRequests({String? userEmail}) {
    final String? filter = userEmail?.trim().toLowerCase();
    final controller = StreamController<List<ChatRequest>>.broadcast();
    List<ChatRequest> fsList = [];
    List<ChatRequest> localList = [];
    List<ChatRequest> domList = [];

    void emitMerged() {
      if (controller.isClosed) return;
      List<ChatRequest> allRequests = [...localList, ...fsList, ...domList];
      if (filter != null) {
        allRequests = allRequests.where((r) => r.userEmail.trim().toLowerCase() == filter).toList();
      }
      
      // Group by userEmail (Chat requests are typically one per user)
      Map<String, List<ChatRequest>> byEmail = {};
      for (var r in allRequests) {
          final email = r.userEmail.trim().toLowerCase();
          if (!byEmail.containsKey(email)) byEmail[email] = [];
          byEmail[email]!.add(r);
      }
      
      List<ChatRequest> winners = [];
      byEmail.forEach((email, list) {
          // Priority: Accepted/Approved > Rejected > Pending
          var winner = list.firstWhere(
            (r) => ['accepted', 'approved'].contains(r.status.toLowerCase()),
            orElse: () => list.firstWhere(
              (r) => r.status.toLowerCase() == 'rejected',
              orElse: () {
                list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
                return list.first;
              },
            ),
          );
          
          // Persistence: Sync update to local storage if remote status changed
          if (winner.status.toLowerCase() != 'pending') {
             var localMatch = localList.where((l) => l.userEmail.trim().toLowerCase() == email).firstOrNull;
             if (localMatch != null && localMatch.status.toLowerCase() == 'pending') {
                saveChatRequestToLocal(winner);
             }
          }
          
          winners.add(winner);
      });
      
      winners.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      controller.add(winners);
    }

    getLocalChatRequests().then((l) { localList = l; emitMerged(); });
    final localSub = _localUpdateSignals.stream.listen((_) async { localList = await getLocalChatRequests(); emitMerged(); });
    
    Query fsQuery = _firestore.collection('chat_requests');
    if (filter != null) fsQuery = fsQuery.where('userEmail', isEqualTo: filter);
    
    final fsSub = fsQuery.snapshots().listen((snap) { fsList = snap.docs.map((d) => ChatRequest.fromFirestore(d)).toList(); emitMerged(); });
    Future<void> updateDomain() async { try { domList = await DomainApiService.fetchChatRequests(); emitMerged(); } catch(e) {} }
    updateDomain();
    final timer = Timer.periodic(const Duration(seconds: 10), (_) => updateDomain());
    controller.onCancel = () { localSub.cancel(); fsSub.cancel(); timer.cancel(); };
    return controller.stream;
  }

  static Future<void> updateChatRequestStatus(String requestId, String status) async {
    await _firestore.collection('chat_requests').doc(requestId).update({'status': status});
    // Update Local
    final prefs = await SharedPreferences.getInstance();
    List<String> locals = prefs.getStringList(_chatRequestsKey) ?? [];
    List<String> updated = [];
    for (var l in locals) {
        var map = json.decode(l);
        if (map['id'] == requestId) map['status'] = status;
        updated.add(json.encode(map));
    }
    await prefs.setStringList(_chatRequestsKey, updated);
    _localUpdateSignals.add(null);
  }

  // ===== CHAT MESSAGES =====

  static Future<void> sendMessage(ChatMessage message) async {
    String finalChatId = message.chatId;
    if (finalChatId.isEmpty) {
      finalChatId = getChatId(message.senderId, message.receiverId);
    }
    
    final messageWithId = message.copyWith(chatId: finalChatId, isRead: false);

    await saveChatMessageToLocal(messageWithId);
    await _firestore
        .collection('chats')
        .doc(finalChatId)
        .collection('messages')
        .add(messageWithId.toFirestore());

    // Update unread count in ChatRequest
    const adminEmail = 'noreenaslam.edu11@gmail.com';
    String studentEmail = message.senderId.toLowerCase() == adminEmail 
        ? message.receiverId.toLowerCase() 
        : message.senderId.toLowerCase();

    final chatReqQuery = await _firestore.collection('chat_requests')
        .where('userEmail', isEqualTo: studentEmail)
        .get();

    if (chatReqQuery.docs.isNotEmpty) {
      final docId = chatReqQuery.docs.first.id;
      final isFromAdmin = message.senderId.toLowerCase() == adminEmail;
      
      await _firestore.collection('chat_requests').doc(docId).update({
        isFromAdmin ? 'studentUnreadMessages' : 'adminUnreadMessages': FieldValue.increment(1)
      });
    }
  }

  static Future<void> saveChatMessageToLocal(ChatMessage message) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> locals = prefs.getStringList('${_chatMessagesKey}_${message.chatId}') ?? [];
    locals.add(json.encode(message.toMap()));
    await prefs.setStringList('${_chatMessagesKey}_${message.chatId}', locals);
    _localUpdateSignals.add(null);
  }

  static Future<List<ChatMessage>> getLocalMessages(String user1, String user2) async {
    final chatId = getChatId(user1, user2);
    final prefs = await SharedPreferences.getInstance();
    List<String> locals = prefs.getStringList('${_chatMessagesKey}_$chatId') ?? [];
    return locals.map((e) => ChatMessage.fromMap(json.decode(e))).toList();
  }

  static Stream<List<ChatMessage>> getMergedMessages(String user1, String user2) {
    final chatId = getChatId(user1, user2);
    final controller = StreamController<List<ChatMessage>>.broadcast();
    List<ChatMessage> fsList = [];
    List<ChatMessage> localList = [];

    void emitMerged() {
        if (controller.isClosed) return;
        final Map<String, ChatMessage> merged = {};
        for (var m in localList) merged[m.timestamp.toIso8601String()] = m;
        for (var m in fsList) merged[m.timestamp.toIso8601String()] = m;
        var result = merged.values.toList();
        result.sort((a, b) => a.timestamp.compareTo(b.timestamp)); // Chronological (WhatsApp style)
        controller.add(result);
    }

    getLocalMessages(user1, user2).then((l) { localList = l; emitMerged(); });
    final localSub = _localUpdateSignals.stream.listen((_) async { localList = await getLocalMessages(user1, user2); emitMerged(); });
    final fsSub = _firestore.collection('chats').doc(chatId).collection('messages').orderBy('timestamp', descending: false).snapshots().listen((snap) {
          fsList = snap.docs.map((d) => ChatMessage.fromFirestore(d)).toList();
          emitMerged();
       });
    controller.onCancel = () { localSub.cancel(); fsSub.cancel(); };
    return controller.stream;
  }

  // ===== PARTICIPATION REQUESTS =====

  static Stream<List<ParticipationRequest>> getMergedParticipationRequests({String? userEmail}) {
    final String? filter = userEmail?.trim().toLowerCase();
    final controller = StreamController<List<ParticipationRequest>>.broadcast();
    List<ParticipationRequest> fsList = [];
    List<ParticipationRequest> localList = [];
    List<ParticipationRequest> domList = [];

    void emitMerged() {
      if (controller.isClosed) return;
      List<ParticipationRequest> all = [...localList, ...fsList, ...domList];
      if (filter != null) {
        all = all.where((r) => r.userEmail.trim().toLowerCase() == filter).toList();
      }
      
      // Group by ID or userEmail_eventId
      Map<String, List<ParticipationRequest>> byKey = {};
      for (var r in all) {
          final key = r.id.isNotEmpty ? r.id : "${r.userEmail}_${r.eventId}";
          if (!byKey.containsKey(key)) byKey[key] = [];
          byKey[key]!.add(r);
      }
      
      List<ParticipationRequest> winners = [];
      byKey.forEach((key, list) {
          // Priority: Accepted/Approved > Rejected > Pending
          var winner = list.firstWhere(
            (r) => ['approved', 'accepted'].contains(r.status.toLowerCase()),
            orElse: () => list.firstWhere(
              (r) => r.status.toLowerCase() == 'rejected',
              orElse: () {
                list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
                return list.first;
              },
            ),
          );
          
          // Persistence: Sync update to local storage
          if (winner.status.toLowerCase() != 'pending') {
             var localMatch = localList.where((l) => (l.id.isNotEmpty && l.id == winner.id) || (l.userEmail == winner.userEmail && l.eventId == winner.eventId)).firstOrNull;
             if (localMatch != null && localMatch.status.toLowerCase() == 'pending') {
                saveParticipationRequestToLocal(winner);
             }
          }
          
          winners.add(winner);
      });
      
      winners.sort((a, b) => b.timestamp.compareTo(a.timestamp));
      controller.add(winners);
    }
    getLocalParticipationRequests().then((list) { localList = list.map((m) => ParticipationRequest.fromJson(m)).toList(); emitMerged(); });
    final localSub = _localUpdateSignals.stream.listen((_) async { localList = (await getLocalParticipationRequests()).map((m) => ParticipationRequest.fromJson(m)).toList(); emitMerged(); });
    
    Query fsQuery = _firestore.collection('participation_requests');
    if (filter != null) fsQuery = fsQuery.where('userEmail', isEqualTo: filter);
    
    final fsSub = fsQuery.snapshots().listen((list) { fsList = list.docs.map((d) => ParticipationRequest.fromFirestore(d)).toList(); emitMerged(); });
    Future<void> updateDomain() async { try { domList = await DomainApiService.fetchParticipationRequests(); emitMerged(); } catch (e) {} }
    updateDomain();
    final timer = Timer.periodic(const Duration(seconds: 10), (_) => updateDomain());
    controller.onCancel = () { localSub.cancel(); fsSub.cancel(); timer.cancel(); };
    return controller.stream;
  }

  static Future<void> submitParticipationRequest(ParticipationRequest request) async {
    final uniqueId = request.id.isEmpty ? const Uuid().v4() : request.id;
    final requestWithId = ParticipationRequest(
      id: uniqueId,
      eventId: request.eventId,
      eventTitle: request.eventTitle,
      userEmail: request.userEmail,
      userName: request.userName,
      userPhone: request.userPhone,
      department: request.department,
      status: request.status,
      timestamp: request.timestamp,
      eventType: request.eventType,
      participantDetails: request.participantDetails,
      isRead: false,
    );
    await saveParticipationRequestToLocal(requestWithId);
    _firestore.collection('participation_requests').doc(uniqueId).set(requestWithId.toFirestore());
    await DomainApiService.syncParticipationRequest(requestWithId.toMap());
  }

  static Future<void> saveParticipationRequestToLocal(ParticipationRequest request) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> locals = prefs.getStringList(_participationRequestsKey) ?? [];
    int existingIndex = -1;
    for (int i = 0; i < locals.length; i++) {
      var map = json.decode(locals[i]);
      if (map['id'] == request.id || (map['userEmail'] == request.userEmail && map['eventId'] == request.eventId)) { existingIndex = i; break; }
    }
    if (existingIndex != -1) locals[existingIndex] = json.encode(request.toMap());
    else locals.add(json.encode(request.toMap()));
    await prefs.setStringList(_participationRequestsKey, locals);
    _localUpdateSignals.add(null);
  }

  static Future<List<Map<String, dynamic>>> getLocalParticipationRequests() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_participationRequestsKey) ?? []).map((e) => json.decode(e) as Map<String, dynamic>).toList();
  }

  static Future<void> updateParticipationRequestStatus(String requestId, String status) async {
    await _firestore.collection('participation_requests').doc(requestId).update({'status': status});
    await _updateLocalParticipationRequestStatus(requestId, status);
  }

  static Future<void> _updateLocalParticipationRequestStatus(String id, String status) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> locals = prefs.getStringList(_participationRequestsKey) ?? [];
    List<String> updated = [];
    for (var l in locals) {
        var map = json.decode(l);
        if (map['id'] == id) map['status'] = status;
        updated.add(json.encode(map));
    }
    await prefs.setStringList(_participationRequestsKey, updated);
    _localUpdateSignals.add(null);
  }

  // ===== BADGE COUNTS =====

  static Stream<int> getMergedPendingChatRequestCount() {
    return getMergedChatRequests().map((list) => list.where((r) => r.status.toLowerCase() == 'pending' && !r.isRead).length);
  }

  static Stream<int> getMergedPendingEventRequestCount() {
    return getMergedEventRequests().map((list) => list.where((r) => r.status.toLowerCase() == 'pending' && !r.isRead).length);
  }

  static Stream<int> getMergedPendingParticipationRequestCount() {
    return getMergedParticipationRequests().map((list) => list.where((r) => r.status.toLowerCase() == 'pending' && !r.isRead).length);
  }

  static Stream<int> getUnreadMessagesCount(String userEmail, {bool isAdmin = false}) {
    final target = userEmail.trim().toLowerCase();
    return getMergedChatRequests().map((list) {
      if (isAdmin) {
        return list.fold(0, (sum, chat) => sum + chat.adminUnreadMessages);
      } else {
        final chat = list.firstWhere((c) => c.userEmail.toLowerCase() == target, 
            orElse: () => ChatRequest(id: '', userName: '', userEmail: '', department: '', mobileNumber: '', session: '', timestamp: DateTime.now()));
        return chat.studentUnreadMessages;
      }
    });
  }

  static Future<void> markMessagesAsRead(String userEmail, {bool isAdmin = false}) async {
    final target = userEmail.trim().toLowerCase();
    final chatReqQuery = await _firestore.collection('chat_requests')
        .where('userEmail', isEqualTo: target)
        .get();

    if (chatReqQuery.docs.isNotEmpty) {
      final docId = chatReqQuery.docs.first.id;
      await _firestore.collection('chat_requests').doc(docId).update({
        isAdmin ? 'adminUnreadMessages' : 'studentUnreadMessages': 0
      });
      _localUpdateSignals.add(null);
    }
  }

  static Stream<int> getAdminChatBadgeCount() {
    return getMergedChatRequests().map((list) {
      int count = 0;
      for (var chat in list) {
        if (chat.status.toLowerCase() == 'pending' && !chat.isRead) count++;
        count += chat.adminUnreadMessages;
      }
      return count;
    });
  }

  static Stream<int> getStudentChatBadgeCount(String email) {
    return getMergedChatRequests(userEmail: email).map((list) {
      if (list.isEmpty) return 0;
      return list.first.studentUnreadMessages;
    });
  }

  static Future<void> markAllChatRequestsAsRead() async {
     final snapshot = await _firestore.collection('chat_requests').where('isRead', isEqualTo: false).get();
     final batch = _firestore.batch();
     for (var doc in snapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
     }
     await batch.commit();

     final prefs = await SharedPreferences.getInstance();
     List<String> locals = prefs.getStringList(_chatRequestsKey) ?? [];
     List<String> updated = [];
     for (var l in locals) {
         var map = json.decode(l);
         map['isRead'] = true;
         updated.add(json.encode(map));
     }
     await prefs.setStringList(_chatRequestsKey, updated);
     _localUpdateSignals.add(null);
  }

  static Future<void> markAllEventRequestsAsRead() async {
     final snapshot = await _firestore.collection('event_requests').where('isRead', isEqualTo: false).get();
     final batch = _firestore.batch();
     for (var doc in snapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
     }
     await batch.commit();

     final prefs = await SharedPreferences.getInstance();
     List<String> locals = prefs.getStringList(_eventRequestsKey) ?? [];
     List<String> updated = [];
     for (var l in locals) {
         var map = json.decode(l);
         map['isRead'] = true;
         updated.add(json.encode(map));
     }
     await prefs.setStringList(_eventRequestsKey, updated);
     _localUpdateSignals.add(null);
  }

  static Future<void> markAllParticipationRequestsAsRead() async {
     final snapshot = await _firestore.collection('participation_requests').where('isRead', isEqualTo: false).get();
     final batch = _firestore.batch();
     for (var doc in snapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
     }
     await batch.commit();

     final prefs = await SharedPreferences.getInstance();
     List<String> locals = prefs.getStringList(_participationRequestsKey) ?? [];
     List<String> updated = [];
     for (var l in locals) {
         var map = json.decode(l);
         map['isRead'] = true;
         updated.add(json.encode(map));
     }
     await prefs.setStringList(_participationRequestsKey, updated);
     _localUpdateSignals.add(null);
  }

  // ===== FEEDBACK =====

  static Stream<int> getFeedbackCount() {
    return _firestore.collection('feedbacks').where('isRead', isEqualTo: false).snapshots().map((snap) => snap.docs.length);
  }

  static Future<void> markAllFeedbacksAsRead() async {
     final snapshot = await _firestore.collection('feedbacks').where('isRead', isEqualTo: false).get();
     final batch = _firestore.batch();
     for (var doc in snapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
     }
     await batch.commit();
     _localUpdateSignals.add(null);
  }

  static Future<void> submitFeedback(FeedbackRequest feedback) async {
    final feedbackWithRead = FeedbackRequest(
      id: feedback.id,
      eventId: feedback.eventId,
      eventTitle: feedback.eventTitle,
      studentName: feedback.studentName,
      mobileNumber: feedback.mobileNumber,
      department: feedback.department,
      feedbackText: feedback.feedbackText,
      timestamp: feedback.timestamp,
      isRead: false,
    );
    await _firestore.collection('feedbacks').add(feedbackWithRead.toMap());
    DomainApiService.syncFeedback(feedbackWithRead.toMap()).catchError((e) {});
  }

  static Stream<List<FeedbackRequest>> getFeedbackStream() {
    return _firestore.collection('feedbacks').orderBy('timestamp', descending: true).snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => FeedbackRequest.fromFirestore(doc)).toList());
  }

  static Future<List<FeedbackRequest>> getAllFeedbacks() async {
    final snapshot = await _firestore.collection('feedbacks').orderBy('timestamp', descending: true).get();
    return snapshot.docs.map((doc) => FeedbackRequest.fromFirestore(doc)).toList();
  }

  static Stream<int> getAcceptedParticipationCount(String eventId) {
    return _firestore.collection('participation_requests').where('eventId', isEqualTo: eventId).where('status', isEqualTo: 'Accepted').snapshots().map((snapshot) => snapshot.docs.length);
  }

  // ===== USER SPECIFIC QUERIES =====

  static Future<String> getChatRequestStatus(String userEmail) async {
    final targetEmail = userEmail.trim().toLowerCase();
    
    // 1. Fetch Local
    final locals = await getLocalChatRequests();
    final localMatch = locals.where((r) => r.userEmail.trim().toLowerCase() == targetEmail).toList();
    
    // 2. Fetch Firestore with Query (Much faster!)
    List<ChatRequest> fsMatch = [];
    try {
      final snapshot = await _firestore
          .collection('chat_requests')
          .where('userEmail', isEqualTo: targetEmail)
          .get(); 
      fsMatch = snapshot.docs.map((d) => ChatRequest.fromFirestore(d)).toList();
    } catch (e) {
      debugPrint('Firestore query status error: $e');
    }

    // 3. Fetch Domain
    List<ChatRequest> domainMatch = [];
    try { 
      domainMatch = (await DomainApiService.fetchChatRequests())
          .where((r) => r.userEmail.trim().toLowerCase() == targetEmail)
          .toList(); 
    } catch (e) {}

    // 4. Priority Deduplication
    final all = [...localMatch, ...fsMatch, ...domainMatch];
    if (all.any((r) => ['accepted', 'approved'].contains(r.status.toLowerCase()))) return 'accepted';
    if (all.any((r) => r.status.toLowerCase() == 'rejected')) return 'rejected';
    if (all.any((r) => r.status.toLowerCase() == 'pending')) return 'pending';
    
    return '';
  }

  static Stream<List<EventRequest>> getMergedUserEventRequests(String userEmail) {
    return getMergedEventRequests(userEmail: userEmail);
  }

  static Stream<List<ChatRequest>> getMergedUserChatRequests(String userEmail) {
    return getMergedChatRequests(userEmail: userEmail);
  }

  static Stream<List<ParticipationRequest>> getMergedUserParticipationRequests(String userEmail) {
    return getMergedParticipationRequests(userEmail: userEmail);
  }

  static Stream<List<ParticipationRequest>> getAllParticipationRequests() {
    return getMergedParticipationRequests();
  }
}