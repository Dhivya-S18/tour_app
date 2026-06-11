import 'dart:convert';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import '../models/user_model.dart';
import '../models/tour_request_model.dart';
import '../models/tour_package_model.dart';
import '../models/guide_model.dart';
import '../models/notification_model.dart';
import 'email_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Manual session tracking for Windows REST bridge
  static String? _restIdToken;
  static String? _restUid;
  static String? _simulatedJwt;

  // Firebase config
  static const String _apiKey = 'AIzaSyD4FeXctZy_l5HBPCoxnQYYF7FW9hdc51I';
  static const String _projectId = 'tour-app-dhivya-19499';

  // Creates an HTTP client that bypasses SSL cert errors on Windows
  http.Client _buildHttpClient() {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final ioClient = HttpClient()
        ..badCertificateCallback =
            (X509Certificate cert, String host, int port) => true;
      return IOClient(ioClient);
    }
    return http.Client();
  }

  // Get current user (standard SDK)
  User? get currentUser => _auth.currentUser;

  // Get current user ID (Standard or REST)
  String? get currentUserId {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return _restUid ?? _auth.currentUser?.uid;
    }
    return _auth.currentUser?.uid;
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Sign up user
  // ──────────────────────────────────────────────────────────────────────────
  Future<String?> signUpUser({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _signUpRest(
          name: name, email: email, password: password, role: role);
    }

    try {
      UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      UserModel user = UserModel(
        uid: credential.user?.uid ?? "",
        name: name,
        email: email,
        role: role,
      );

      if (user.uid.isNotEmpty) {
        await _firestore
            .collection('users')
            .doc(user.uid)
            .set(user.toMap())
            .timeout(const Duration(seconds: 10), onTimeout: () {
          throw Exception("Firestore Timeout.");
        });
        generateSimulatedJWT(user.uid, user.email, user.role);
        return null;
      } else {
        return "Failed to create user ID.";
      }
    } on FirebaseAuthException catch (e) {
      return _friendlyAuthError(e.code, e.message);
    } catch (e) {
      return e.toString();
    }
  }

  // REST-based signup for Windows
  Future<String?> _signUpRest({
    required String name,
    required String email,
    required String password,
    required String role,
  }) async {
    try {
      final client = _buildHttpClient();

      // Step 1: Create account via Firebase Auth REST
      final authUrl = Uri.parse(
          'https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=$_apiKey');

      final authResponse = await client
          .post(
            authUrl,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email,
              'password': password,
              'returnSecureToken': true,
            }),
          )
          .timeout(const Duration(seconds: 15));

      // Safely decode JSON
      Map<String, dynamic> authData;
      if (authResponse.headers['content-type']?.contains('application/json') ??
          false) {
        authData = jsonDecode(authResponse.body);
      } else {
        return "Server Error: Received HTML instead of JSON. Please check if Identity Toolkit API is enabled in Google Cloud Console.";
      }

      if (authResponse.statusCode != 200) {
        final errorCode = authData['error']?['message'] ?? 'UNKNOWN';

        // --- REPAIR LOGIC: If user exists in Auth but is missing from Firestore ---
        if (errorCode.contains('EMAIL_EXISTS')) {
          final signInUrl = Uri.parse('https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$_apiKey');
          final signInResponse = await client.post(
            signInUrl,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email, 'password': password, 'returnSecureToken': true}),
          ).timeout(const Duration(seconds: 10));

          if (signInResponse.statusCode == 200) {
            final signInData = jsonDecode(signInResponse.body);
            final String repairId = signInData['localId'];
            final String repairToken = signInData['idToken'];
            
            // Proceed to Step 2 with the repair token
            return await _saveUserToFirestoreRest(
              uid: repairId,
              name: name,
              email: email,
              role: role,
              idToken: repairToken,
            );
          }
        }

        return _friendlyRestError(errorCode);
      }

      final String uid = authData['localId'];
      final String idToken = authData['idToken'];

      // Step 2: Save user data to Firestore via REST
      final firestoreError = await _saveUserToFirestoreRest(
        uid: uid,
        name: name,
        email: email,
        role: role,
        idToken: idToken,
      );
      if (firestoreError != null) return firestoreError;

      // Save session for REST calls
      _restIdToken = idToken;
      _restUid = uid;
      generateSimulatedJWT(uid, email, role);

      return null; // success
    } catch (e) {
      return "Signup failed: ${e.toString()}";
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Login user
  // ──────────────────────────────────────────────────────────────────────────
  Future<String?> loginUser({
    required String email,
    required String password,
    required String selectedRole,
  }) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _loginRest(
          email: email, password: password, selectedRole: selectedRole);
    }

    try {
      UserCredential userCredential =
          await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final String? uid = userCredential.user?.uid;
      if (uid == null) return "Login Failed";

      DocumentSnapshot userDoc = await _firestore
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 10), onTimeout: () {
        throw Exception("Firestore Timeout.");
      });

      if (!userDoc.exists) {
        await _auth.signOut();
        return "User record not found in Firestore.";
      }

      String roleInDb = userDoc.get('role');
      if (roleInDb != selectedRole) {
        await _auth.signOut();
        return "Invalid role. Please select the correct role.";
      }

      generateSimulatedJWT(uid, email, roleInDb);
      return null;
    } on FirebaseAuthException catch (e) {
      return _friendlyAuthError(e.code, e.message);
    } catch (e) {
      return e.toString().contains("Timeout")
          ? "Connection Timeout. Please check internet."
          : "Login Failed";
    }
  }

  // REST-based login for Windows
  Future<String?> _loginRest({
    required String email,
    required String password,
    required String selectedRole,
  }) async {
    try {
      final client = _buildHttpClient();

      // Step 1: Sign in via Firebase Auth REST
      final authUrl = Uri.parse(
          'https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=$_apiKey');

      final authResponse = await client
          .post(
            authUrl,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email,
              'password': password,
              'returnSecureToken': true,
            }),
          )
          .timeout(const Duration(seconds: 15));

      // Safely decode JSON
      Map<String, dynamic> authData;
      if (authResponse.headers['content-type']?.contains('application/json') ??
          false) {
        authData = jsonDecode(authResponse.body);
      } else {
        return "Server Error: Received HTML. Please check if Identity Toolkit API is enabled.";
      }

      if (authResponse.statusCode != 200) {
        final errorCode = authData['error']?['message'] ?? 'UNKNOWN';
        return _friendlyRestError(errorCode);
      }

      final String uid = authData['localId'];
      final String idToken = authData['idToken'];

      // Step 2: Fetch user role from Firestore via REST
      final roleResult = await _getUserRoleRest(uid: uid, idToken: idToken);
      if (roleResult['error'] != null) return roleResult['error'];

      final String roleInDb = roleResult['role']!;

      if (roleInDb != selectedRole) {
        return "Invalid role. Please select the correct role.";
      }

      // Save session for REST calls
      _restIdToken = idToken;
      _restUid = uid;
      generateSimulatedJWT(uid, email, roleInDb);

      return null; // success

    } catch (e) {
      return "Login failed: ${e.toString()}";
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Firestore REST Helpers
  // ──────────────────────────────────────────────────────────────────────────

  /// Save user document via Firestore REST API
  Future<String?> _saveUserToFirestoreRest({
    required String uid,
    required String name,
    required String email,
    required String role,
    required String idToken,
  }) async {
    try {
      final client = _buildHttpClient();
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents/users/$uid?key=$_apiKey',
      );

      final body = jsonEncode({
        'fields': {
          'uid': {'stringValue': uid},
          'name': {'stringValue': name},
          'email': {'stringValue': email},
          'role': {'stringValue': role},
        }
      });

      final response = await client
          .patch(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return null;
      } else {
        // Safely decode JSON
        Map<String, dynamic> errData;
        if (response.headers['content-type']?.contains('application/json') ?? false) {
          errData = jsonDecode(response.body);
        } else {
          return "Server Error: Firestore returned HTML instead of JSON. Check if Firestore API is enabled.";
        }

        final errMsg = errData['error']?['message'] ?? 'Firestore write failed';
        
        if (errMsg.contains("Cloud Firestore API has not been used")) {
          return "Firestore API not enabled. Please enable it in Google Cloud Console:\n"
                 "https://console.cloud.google.com/apis/api/firestore.googleapis.com/overview?project=$_projectId";
        }
        
        return "Firestore Error: $errMsg";
      }
    } catch (e) {
      // Non-fatal — signup auth was successful, Firestore save failed
      return null;
    }
  }

  /// Get user role from Firestore via REST API
  Future<Map<String, String?>> _getUserRoleRest({
    required String uid,
    required String idToken,
  }) async {
    try {
      final client = _buildHttpClient();
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents/users/$uid?key=$_apiKey',
      );

      final response = await client
          .get(url, headers: {
            'Authorization': 'Bearer $idToken',
          })
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        // Safely decode JSON
        Map<String, dynamic> data;
        if (response.headers['content-type']?.contains('application/json') ?? false) {
          data = jsonDecode(response.body);
        } else {
          return {'error': 'Server Error: Received HTML instead of JSON from Firestore.'};
        }

        final fields = data['fields'];
        if (fields == null) {
          return {'error': 'User record not found in Firestore.'};
        }
        final role = fields['role']?['stringValue'] as String?;
        if (role == null) {
          return {'error': 'User role not found.'};
        }
        return {'role': role};
      } else if (response.statusCode == 404) {
        return {'error': 'User record not found in Firestore.'};
      } else {
        // Safely decode JSON
        Map<String, dynamic> errData;
        if (response.headers['content-type']?.contains('application/json') ?? false) {
          errData = jsonDecode(response.body);
        } else {
          return {'error': 'Server Error: Received HTML. Check Firestore API status.'};
        }

        final errMsg = errData['error']?['message'] ?? 'Firestore read failed';
        
        if (errMsg.contains("Cloud Firestore API has not been used")) {
          return {
            'error': "Firestore API not enabled. Please click this link and click ENABLE:\n"
                     "https://console.cloud.google.com/apis/api/firestore.googleapis.com/overview?project=$_projectId"
          };
        }
        
        return {'error': errMsg};
      }
    } catch (e) {
      return {'error': 'Could not fetch user data: $e'};
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Sign out
  // ──────────────────────────────────────────────────────────────────────────
  Future<void> signOut() async {
    try {
      _restIdToken = null;
      _restUid = null;
      _simulatedJwt = null;
      await _auth.signOut();
    } catch (_) {}
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Simulated JWT Logic
  // ──────────────────────────────────────────────────────────────────────────

  /// Generate a simulated JWT token for the user
  String generateSimulatedJWT(String userId, String email, String role) {
    final payload = {
      'userId': userId,
      'email': email,
      'role': role,
      'iat': DateTime.now().millisecondsSinceEpoch,
      'exp': DateTime.now().add(const Duration(hours: 24)).millisecondsSinceEpoch,
    };
    
    // Simulate encoding (Base64)
    final token = base64Encode(utf8.encode(jsonEncode(payload)));
    _simulatedJwt = token;
    return token;
  }

  /// Get the current simulated JWT token
  String? get currentJWT => _simulatedJwt;

  /// Validate a simulated JWT token
  bool validateSimulatedJWT(String? token) {
    if (token == null || token.isEmpty) return false;
    try {
      final decoded = jsonDecode(utf8.decode(base64Decode(token)));
      final exp = decoded['exp'] as int;
      if (DateTime.now().millisecondsSinceEpoch > exp) return false;
      return true;
    } catch (e) {
      return false;
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Get User Role from Firestore (used by AuthWrapper)
  // On Windows, returns null so AuthWrapper goes to LoginScreen
  // ──────────────────────────────────────────────────────────────────────────
  Future<String?> getUserRole(String uid) async {
    final user = await getUserData(uid);
    return user?.role;
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Get Full User Data (used by HomeScreen to show name)
  // ──────────────────────────────────────────────────────────────────────────
  Future<UserModel?> getUserData(String uid) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getUserDataRest(uid);
    }
    try {
      DocumentSnapshot doc = await _firestore
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 5));
      if (doc.exists) {
        return UserModel.fromMap(doc.data() as Map<String, dynamic>);
      }
    } catch (e) {
      // ignore
    }
    return null;
  }

  // Windows REST implementation for fetching user data
  Future<UserModel?> _getUserDataRest(String uid) async {
    try {
      // We need a fresh token for REST
      // If signed out, this logic will skip and return null
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return null;

      final client = _buildHttpClient();
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents/users/$uid?key=$_apiKey',
      );

      final response = await client.get(url, headers: {
        'Authorization': 'Bearer $idToken',
      }).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final fields = data['fields'];
        if (fields == null) return null;

        return UserModel(
          uid: fields['uid']?['stringValue'] ?? uid,
          name: fields['name']?['stringValue'] ?? 'User',
          email: fields['email']?['stringValue'] ?? '',
          role: fields['role']?['stringValue'] ?? 'User',
        );
      }
    } catch (e) {
      // ignore
    }
    return null;
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Module 4 & 5: Booking & Admin Methods
  // ──────────────────────────────────────────────────────────────────────────

  /// Submit a new tour request (User side)
  Future<String?> submitTourRequest(TourRequestModel request) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _submitTourRequestRest(request);
    }
    try {
      await _firestore
          .collection('requests')
          .doc(request.id)
          .set(request.toMap())
          .timeout(const Duration(seconds: 10));
      return null;
    } catch (e) {
      return "Error submitting request: $e";
    }
  }

  /// REST bridge for submitting tour request
  Future<String?> _submitTourRequestRest(TourRequestModel request) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return "User session expired. Please log in.";

      final client = _buildHttpClient();
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents/requests/${request.id}?key=$_apiKey',
      );

      final Map<String, dynamic> fields = {};
      request.toMap().forEach((key, value) {
        if (value is String) fields[key] = {'stringValue': value};
        if (value is int) fields[key] = {'integerValue': value.toString()};
        if (value is bool) fields[key] = {'booleanValue': value};
      });

      final response = await client
          .patch(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({'fields': fields}),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) return null;
      return "REST Submit Error: ${response.body}";
    } catch (e) {
      return "Exception submitting request: $e";
    }
  }

  /// Get all requests (Admin side)
  Future<List<TourRequestModel>> getAllTourRequests() async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getAllTourRequestsRest();
    }
    try {
      final querySnapshot = await _firestore
          .collection('requests')
          .orderBy('startDate', descending: true)
          .get()
          .timeout(const Duration(seconds: 10));
      
      return querySnapshot.docs
          .map((doc) => TourRequestModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// REST bridge for fetching all requests
  Future<List<TourRequestModel>> _getAllTourRequestsRest() async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return [];

      final client = _buildHttpClient();
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents/requests?key=$_apiKey',
      );

      final response = await client.get(url, headers: {
        'Authorization': 'Bearer $idToken',
      }).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> documents = data['documents'] ?? [];
        return documents.map((doc) => TourRequestModel.fromMap(_flattenRestDocument(doc), (doc['name'] as String).split('/').last)).toList();
      }
    } catch (e) {
      print("DEBUG: getAllTourRequests error: $e");
    }
    return [];
  }

  /// Get user-specific requests
  Future<List<TourRequestModel>> getUserRequests(String userId) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getUserRequestsRest(userId);
    }
    try {
      final querySnapshot = await _firestore
          .collection('requests')
          .where('userId', isEqualTo: userId)
          .orderBy('startDate', descending: true)
          .get()
          .timeout(const Duration(seconds: 10));
      
      return querySnapshot.docs
          .map((doc) => TourRequestModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// REST bridge for fetching user-specific requests
  Future<List<TourRequestModel>> _getUserRequestsRest(String userId) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return [];

      final client = _buildHttpClient();
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents:runQuery?key=$_apiKey',
      );

      final queryBody = {
        'structuredQuery': {
          'from': [{'collectionId': 'requests'}],
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': 'userId'},
              'op': 'EQUAL',
              'value': {'stringValue': userId}
            }
          }
        }
      };

      final response = await client.post(
        url,
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(queryBody),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final List<TourRequestModel> results = [];

        for (var item in data) {
          if (item.containsKey('document')) {
            final doc = item['document'];
            results.add(TourRequestModel.fromMap(_flattenRestDocument(doc), (doc['name'] as String).split('/').last));
          }
        }
        return results;
      } else {
        print("DEBUG: _getUserRequestsRest failure: ${response.statusCode} - ${response.body}");
        final all = await _getAllTourRequestsRest();
        return all.where((r) => r.userId == userId).toList();
      }
    } catch (e) {
      print("DEBUG: getUserRequests exception: $e");
    }
    return [];
  }

  // ──────────────────────────────────────────────────────────────────────────
  // User Management Logic (Admin only)
  // ──────────────────────────────────────────────────────────────────────────

  /// Fetch all users with role 'User'
  Future<List<UserModel>> getAllUsers() async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getAllUsersRest();
    }
    try {
      final querySnapshot = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'User')
          .get()
          .timeout(const Duration(seconds: 10));
      
      return querySnapshot.docs
          .map((doc) => UserModel.fromMap(doc.data()))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// REST bridge for fetching all users
  Future<List<UserModel>> _getAllUsersRest() async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return [];

      final client = _buildHttpClient();
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents:runQuery?key=$_apiKey',
      );

      final queryBody = {
        'structuredQuery': {
          'from': [{'collectionId': 'users'}],
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': 'role'},
              'op': 'EQUAL',
              'value': {'stringValue': 'User'}
            }
          }
        }
      };

      final response = await client.post(
        url,
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(queryBody),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final List<UserModel> results = [];

        for (var item in data) {
          if (item.containsKey('document')) {
            final doc = item['document'];
            final Map<String, dynamic> fields = doc['fields'] ?? {};
            final Map<String, dynamic> flatMap = {};
            
            fields.forEach((k, v) {
              if (v.containsKey('stringValue')) flatMap[k] = v['stringValue'];
            });
            results.add(UserModel.fromMap(flatMap));
          }
        }
        return results;
      }
    } catch (e) { /* ignore */ }
    return [];
  }

  /// Get confirmed packages for a specific user
  Future<List<TourPackageModel>> getUserConfirmedPackages(String userId) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getUserConfirmedPackagesRest(userId);
    }
    try {
      final querySnapshot = await _firestore
          .collection('packages')
          .where('userId', isEqualTo: userId)
          .where('status', isEqualTo: 'Confirmed')
          .get()
          .timeout(const Duration(seconds: 10));
      
      return querySnapshot.docs
          .map((doc) => TourPackageModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// REST bridge for user confirmed packages
  Future<List<TourPackageModel>> _getUserConfirmedPackagesRest(String userId) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return [];

      final client = _buildHttpClient();
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents:runQuery?key=$_apiKey',
      );

      final queryBody = {
        'structuredQuery': {
          'from': [{'collectionId': 'packages'}],
          'where': {
            'compositeFilter': {
              'op': 'AND',
              'filters': [
                {
                  'fieldFilter': {
                    'field': {'fieldPath': 'userId'},
                    'op': 'EQUAL',
                    'value': {'stringValue': userId}
                  }
                },
                {
                  'fieldFilter': {
                    'field': {'fieldPath': 'status'},
                    'op': 'EQUAL',
                    'value': {'stringValue': 'Confirmed'}
                  }
                }
              ]
            }
          }
        }
      };

      final response = await client.post(
        url,
        headers: {
          'Authorization': 'Bearer $idToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(queryBody),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        final List<TourPackageModel> results = [];

        for (var item in data) {
          if (item.containsKey('document')) {
            final doc = item['document'];
            final String name = (doc['name'] as String).split('/').last;
            final Map<String, dynamic> fields = doc['fields'] ?? {};
            final Map<String, dynamic> flatMap = {};
            
            fields.forEach((k, v) {
              if (v.containsKey('stringValue')) flatMap[k] = v['stringValue'];
              if (v.containsKey('doubleValue')) flatMap[k] = v['doubleValue'];
              if (v.containsKey('integerValue')) flatMap[k] = int.parse(v['integerValue']);
              if (v.containsKey('booleanValue')) flatMap[k] = v['booleanValue'];
            });
            results.add(TourPackageModel.fromMap(flatMap, name));
          }
        }
        return results;
      }
    } catch (e) { /* ignore */ }
    return [];
  }

  /// Create a package and update request status (Admin side)
  Future<String?> createTourPackage(TourPackageModel package) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _createTourPackageRest(package);
    }
    try {
      final batch = _firestore.batch();
      final packageRef = _firestore.collection('packages').doc(package.id);
      batch.set(packageRef, package.toMap());
      
      // Only update request if it exists (not for seeded packages)
      if (package.requestId.isNotEmpty) {
        final requestRef = _firestore.collection('requests').doc(package.requestId);
        batch.update(requestRef, {'status': 'Package Created'});
      }
      
      await batch.commit().timeout(const Duration(seconds: 10));

      if (package.requestId.isNotEmpty) {
        final reqDoc = await _firestore.collection('requests').doc(package.requestId).get();
        if (reqDoc.exists) {
          final reqData = reqDoc.data()!;
          for (var gid in package.guideIds) {
            await _firestore.collection('guideBookings').add({
              'guideId': gid,
              'startDate': reqData['startDate'],
              'endDate': reqData['endDate'],
              'packageId': package.id,
            });
          }
        }
        await addNotification(NotificationModel(
          id: "", userId: package.userId, 
          message: "Your tour package is ready!", 
          type: "package", 
          timestamp: DateTime.now()
        ));
      }
      return null;
    } catch (e) {
      return "Error creating package: $e";
    }
  }

  /// REST bridge for creating package
  Future<String?> _createTourPackageRest(TourPackageModel package) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return "Expired session.";
      final client = _buildHttpClient();
      
      final packageUrl = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/packages/${package.id}?key=$_apiKey');
      
      final Map<String, dynamic> f = {};
      package.toMap().forEach((k, v) {
        if (v is String) {
          f[k] = {'stringValue': v};
        } else if (v is bool) {
          f[k] = {'booleanValue': v};
        } else if (v is int) {
          // Explicit integerValue for Firestore REST
          f[k] = {'integerValue': v.toString()};
        } else if (v is double) {
          f[k] = {'doubleValue': v};
        } else if (v is List) {
          f[k] = {
            'arrayValue': {
              'values': v.map((ev) => {'stringValue': ev.toString()}).toList()
            }
          };
        }
      });

      final res = await client.patch(packageUrl, headers: {'Authorization': 'Bearer $idToken'}, body: jsonEncode({'fields': f}));
      if (res.statusCode != 200) {
        print("DEBUG: Create Package REST error: ${res.statusCode} - ${res.body}");
        return "REST Error: ${res.statusCode}";
      }

      if (package.requestId.isNotEmpty) {
        final requestUrl = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/requests/${package.requestId}?updateMask.fieldPaths=status&key=$_apiKey');
        await client.patch(requestUrl, headers: {'Authorization': 'Bearer $idToken'}, body: jsonEncode({
          'fields': {'status': {'stringValue': 'Package Created'}}
        }));
      }
      return null;
    } catch (e) {
      print("DEBUG: Exception in _createTourPackageRest: $e");
      return "Exception: $e";
    }
  }

  /// Get packages for a specific user (User side - Module 6)
  Future<List<TourPackageModel>> getUserPackages(String userId) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getUserPackagesRest(userId);
    }
    try {
      final querySnapshot = await _firestore
          .collection('packages')
          .where('userId', isEqualTo: userId)
          .where('status', isEqualTo: 'Pending')
          .get()
          .timeout(const Duration(seconds: 10));
      
      return querySnapshot.docs
          .map((doc) => TourPackageModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// REST bridge for fetching user packages
  Future<List<TourPackageModel>> _getUserPackagesRest(String userId) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return [];

      final client = _buildHttpClient();
      // Google Cloud Firestore Structured Query for REST
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents:runQuery?key=$_apiKey',
      );

      final query = {
        'structuredQuery': {
          'from': [{'collectionId': 'packages'}],
          'where': {
            'compositeFilter': {
              'op': 'AND',
              'filters': [
                {
                  'fieldFilter': {
                    'field': {'fieldPath': 'userId'},
                    'op': 'EQUAL',
                    'value': {'stringValue': userId}
                  }
                },
                {
                  'fieldFilter': {
                    'field': {'fieldPath': 'status'},
                    'op': 'EQUAL',
                    'value': {'stringValue': 'Pending'}
                  }
                }
              ]
            }
          }
        }
      };

      final response = await client.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode(query),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> results = jsonDecode(response.body);
        final List<TourPackageModel> packages = [];
        
        for (var result in results) {
          final doc = result['document'];
          if (doc == null) continue;
          
          final String docId = (doc['name'] as String).split('/').last;
          final Map<String, dynamic> fields = doc['fields'] ?? {};
          final Map<String, dynamic> flatMap = {};
          
          fields.forEach((k, v) {
            if (v.containsKey('integerValue')) flatMap[k] = int.parse(v['integerValue']);
            if (v.containsKey('booleanValue')) flatMap[k] = v['booleanValue'];
            if (v.containsKey('arrayValue')) {
              flatMap[k] = (v['arrayValue']['values'] as List? ?? []).map((ev) => ev.values.first.toString()).toList();
            }
          });
          packages.add(TourPackageModel.fromMap(flatMap, docId));
        }
        return packages;
      }
    } catch (e) {
      // ignore
    }
    return [];
  }

  /// Accept a package (User side - Module 6)
  Future<String?> acceptPackage(String packageId, String requestId, String userId) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _acceptPackageRest(packageId, requestId, userId);
    }
    try {
      final batch = _firestore.batch();
      
      // 1. Create Booking
      final bookingId = "BK_${DateTime.now().millisecondsSinceEpoch}";
      final bookingRef = _firestore.collection('bookings').doc(bookingId);
      batch.set(bookingRef, {
        'packageId': packageId,
        'requestId': requestId,
        'userId': userId,
        'status': 'Accepted',
        'createdAt': DateTime.now().toIso8601String(),
      });
      
      // 2. Update Request & Package Status
      batch.update(_firestore.collection('requests').doc(requestId), {'status': 'Accepted'});
      batch.update(_firestore.collection('packages').doc(packageId), {'status': 'Accepted'});
      
      await batch.commit().timeout(const Duration(seconds: 10));
      return null;
    } catch (e) {
      return "Error accepting package: $e";
    }
  }

  /// REST bridge for accepting package
  Future<String?> _acceptPackageRest(String packageId, String requestId, String userId) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return "Expired session.";

      final client = _buildHttpClient();
      
      // 1. Create Booking
      final bookingId = "BK_${DateTime.now().millisecondsSinceEpoch}";
      final bUrl = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents/bookings/$bookingId?key=$_apiKey',
      );
      final bBody = {
        'fields': {
          'packageId': {'stringValue': packageId},
          'requestId': {'stringValue': requestId},
          'userId': {'stringValue': userId},
          'status': {'stringValue': 'Accepted'},
          'createdAt': {'stringValue': DateTime.now().toIso8601String()},
        }
      };
      await client.patch(bUrl, headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
      }, body: jsonEncode(bBody));

      // 2. Update Request Status
      final rUrl = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents/requests/$requestId?updateMask.fieldPaths=status&key=$_apiKey',
      );
      await client.patch(rUrl, headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
      }, body: jsonEncode({
        'fields': {'status': {'stringValue': 'Accepted'}}
      }));

      // 3. Update Package Status
      final pUrl = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId'
        '/databases/(default)/documents/packages/$packageId?updateMask.fieldPaths=status&key=$_apiKey',
      );
      await client.patch(pUrl, headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $idToken',
      }, body: jsonEncode({
        'fields': {'status': {'stringValue': 'Accepted'}}
      }));

      return null;
    } catch (e) {
      return "REST Accept package exception: $e";
    }
  }

  /// Get Available Guides (Real implementation)
  Future<List<GuideModel>> getAvailableGuides(DateTime start, DateTime end) async {
    final allGuides = await getAllGuides();
    final List<GuideModel> available = [];
    for (var g in allGuides) {
      if (await isGuideAvailable(g.id, start, end)) {
        available.add(g);
      }
    }
    return available;
  }

  // Helper to get token for REST calls from SDK if available
  Future<String?> _getFreshTokenRest() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.windows && _restIdToken != null) {
        return _restIdToken;
      }
      if (_auth.currentUser != null) {
        return await _auth.currentUser!.getIdToken(true);
      }
    } catch (_) {}
    return null;
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Friendly error messages
  // ──────────────────────────────────────────────────────────────────────────
  String _friendlyAuthError(String code, String? message) {
    switch (code) {
      case 'email-already-in-use':
        return "This email is already registered. Please log in.";
      case 'invalid-email':
        return "Please enter a valid email address.";
      case 'weak-password':
        return "Password is too weak. Use at least 6 characters.";
      case 'user-not-found':
      case 'invalid-credential':
        return "No account found or incorrect password.";
      case 'wrong-password':
        return "Incorrect password. Please try again.";
      case 'user-disabled':
        return "This account has been disabled.";
      case 'too-many-requests':
        return "Too many attempts. Please wait and try again.";
      case 'network-request-failed':
        return "Network error. Please check your internet connection.";
      default:
        return message ?? "Authentication failed. Please try again.";
    }
  }

  String _friendlyRestError(String code) {
    // Handle codes that come with extra detail after a space
    final baseCode = code.contains(' ') ? code.split(' ').first : code;
    switch (baseCode) {
      case 'EMAIL_EXISTS':
        return "This email is already registered. Please log in.";
      case 'INVALID_EMAIL':
        return "Please enter a valid email address.";
      case 'WEAK_PASSWORD':
        return "Password is too weak. Use at least 6 characters.";
      case 'EMAIL_NOT_FOUND':
      case 'INVALID_LOGIN_CREDENTIALS':
        return "No account found or incorrect password.";
      case 'INVALID_PASSWORD':
        return "Incorrect password. Please try again.";
      case 'USER_DISABLED':
        return "This account has been disabled.";
      case 'TOO_MANY_ATTEMPTS_TRY_LATER':
        return "Too many attempts. Please wait and try again.";
      case 'OPERATION_NOT_ALLOWED':
      case 'CONFIGURATION_NOT_FOUND':
        return "Email/Password auth is not enabled. Go to Firebase Console → Authentication → Enable Email/Password.";
      default:
        return "Auth error: $code";
    }
  }

  /// Get official bookings for a user (User side - Module 7)
  Future<List<Map<String, dynamic>>> getUserBookings(String userId) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getUserBookingsRest(userId);
    }
    try {
      final snapshot = await _firestore
          .collection('bookings')
          .where('userId', isEqualTo: userId)
          .get()
          .timeout(const Duration(seconds: 10));
      
      return snapshot.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList();
    } catch (e) {
      return [];
    }
  }

  /// REST bridge for fetching user bookings
  Future<List<Map<String, dynamic>>> _getUserBookingsRest(String userId) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return [];

      final client = _buildHttpClient();
      final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents:runQuery?key=$_apiKey');

      final query = {
        'structuredQuery': {
          'from': [{'collectionId': 'bookings'}],
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': 'userId'},
              'op': 'EQUAL',
              'value': {'stringValue': userId}
            }
          }
        }
      };

      final response = await client.post(url, headers: {'Authorization': 'Bearer $idToken'}, body: jsonEncode(query));

      if (response.statusCode == 200) {
        final List<dynamic> results = jsonDecode(response.body);
        final List<Map<String, dynamic>> bookings = [];
        for (var res in results) {
          final doc = res['document'];
          if (doc == null) continue;
          bookings.add(_flattenRestDocument(doc));
        }
        return bookings;
      }
    } catch (e) { /* ignore */ }
    return [];
  }

  /// Get a single package by ID (User side - Module 7 Join logic)
  Future<TourPackageModel?> getPackageById(String packageId) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getPackageByIdRest(packageId);
    }
    try {
      final doc = await _firestore.collection('packages').doc(packageId).get();
      if (doc.exists) return TourPackageModel.fromMap(doc.data()!, doc.id);
    } catch (e) { /* ignore */ }
    return null;
  }

  /// REST bridge for fetching single package
  Future<TourPackageModel?> _getPackageByIdRest(String packageId) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return null;

      final client = _buildHttpClient();
      final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/packages/$packageId?key=$_apiKey');

      final response = await client.get(url, headers: {'Authorization': 'Bearer $idToken'});
      if (response.statusCode == 200) {
        final Map<String, dynamic> doc = jsonDecode(response.body);
        final Map<String, dynamic> fields = doc['fields'] ?? {};
        final Map<String, dynamic> flat = {};
        fields.forEach((k, v) => flat[k] = v.values.first);
        return TourPackageModel.fromMap(flat, packageId);
      }
    } catch (e) { /* ignore */ }
    return null;
  }

  /// Cancel a booking (User side - Module 7 option)
  // Process cancellation via REST
  Future<String?> _cancelBookingRest(String bookingId, [String? requestId, String? packageId]) async {
    try {
      final token = await _getFreshTokenRest();
      if (token == null) return "Expired session.";
      final client = _buildHttpClient();
      
      // Update Booking
      final bUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings/$bookingId?updateMask.fieldPaths=status&key=$_apiKey';
      await client.patch(Uri.parse(bUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
        'fields': {'status': {'stringValue': 'Cancelled'}}
      }));

      // Update Request if exists
      if (requestId != null && requestId.isNotEmpty) {
        final rUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/requests/$requestId?updateMask.fieldPaths=status&key=$_apiKey';
        await client.patch(Uri.parse(rUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({'fields': {'status': {'stringValue': 'Cancelled'}}}));
      }

      // Update Package if exists
      if (packageId != null && packageId.isNotEmpty && packageId != 'Custom') {
        final pUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/packages/$packageId?updateMask.fieldPaths=status&key=$_apiKey';
        await client.patch(Uri.parse(pUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({'fields': {'status': {'stringValue': 'Cancelled'}}}));
      }

      // Send cancellation email via REST
      try {
        final bSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings/$bookingId?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
        if (bSnap.statusCode == 200) {
          final bFields = jsonDecode(bSnap.body)['fields'] ?? {};
          final uid = bFields['userId']?['stringValue'] ?? '';
          final destination = bFields['destination']?['stringValue'] ?? 'Trip';
          
          if (uid.isNotEmpty) {
            final uSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/users/$uid?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
            if (uSnap.statusCode == 200) {
              final uFields = jsonDecode(uSnap.body)['fields'] ?? {};
              final email = uFields['email']?['stringValue'] ?? '';
              final name = uFields['name']?['stringValue'] ?? 'Traveler';
              if (email.isNotEmpty) {
                EmailService.setRestToken(token);
                await EmailService().sendCancellationConfirmation(toEmail: email, userName: name, destination: destination);
              }
            }
          }
        }
      } catch (e) { debugPrint('[REST Email] Cancellation email failed: $e'); }

      // Handle Refund Logic via REST
      try {
        final payQueryUrl = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents:runQuery?key=$_apiKey');
        final query = {
          'structuredQuery': {
            'from': [{'collectionId': 'payments'}],
            'where': {
              'fieldFilter': {
                'field': {'fieldPath': 'bookingId'},
                'op': 'EQUAL',
                'value': {'stringValue': bookingId}
              }
            }
          }
        };
        final payRes = await client.post(payQueryUrl, headers: {'Authorization': 'Bearer $token'}, body: jsonEncode(query));
        if (payRes.statusCode == 200) {
          final List results = jsonDecode(payRes.body);
          for (var r in results) {
            final doc = r['document'];
            if (doc == null) continue;
            final f = doc['fields'] ?? {};
            if (f['paymentStatus']?['stringValue'] == 'Success') {
              final payId = (doc['name'] as String).split('/').last;
              final amount = double.tryParse((f['amount']?.values?.first ?? '0').toString()) ?? 0.0;
              final refundAmount = amount * 0.9; // 10% reduction
              
              final updateUrl = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/payments/$payId?updateMask.fieldPaths=paymentStatus&updateMask.fieldPaths=refundAmount&key=$_apiKey');
              await client.patch(updateUrl, headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
                'fields': {
                  'paymentStatus': {'stringValue': 'Refunded'},
                  'refundAmount': {'doubleValue': refundAmount}
                }
              }));
            }
          }
        }
      } catch (e) { debugPrint('[REST Refund] Refund processing failed: $e'); }

      // Release assigned guides
      try {
        final gbQueryUrl = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents:runQuery?key=$_apiKey');
        final query = {
          'structuredQuery': {
            'from': [{'collectionId': 'guideBookings'}],
            'where': {
              'compositeFilter': {
                'op': 'OR',
                'filters': [
                  {'fieldFilter': {'field': {'fieldPath': 'bookingId'}, 'op': 'EQUAL', 'value': {'stringValue': bookingId}}},
                  if (packageId != null && packageId.isNotEmpty)
                    {'fieldFilter': {'field': {'fieldPath': 'packageId'}, 'op': 'EQUAL', 'value': {'stringValue': packageId}}}
                ]
              }
            }
          }
        };
        final gbRes = await client.post(gbQueryUrl, headers: {'Authorization': 'Bearer $token'}, body: jsonEncode(query));
        if (gbRes.statusCode == 200) {
          final List results = jsonDecode(gbRes.body);
          for (var r in results) {
            final doc = r['document'];
            if (doc == null) continue;
            final gbDocPath = doc['name'] as String;
            final deleteUrl = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/$gbDocPath?key=$_apiKey');
            await client.delete(deleteUrl, headers: {'Authorization': 'Bearer $token'});
          }
        }
      } catch (e) { debugPrint('[REST Release] Guide release failed: $e'); }

      return null;
    } catch (e) { return "REST Cancellation error: $e"; }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Advanced Admin: Guide Management
  // ──────────────────────────────────────────────────────────────────────────

  Future<String?> addGuide(GuideModel guide) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _addGuideRest(guide);
    }
    try {
      await _firestore.collection('guides').doc(guide.id).set(guide.toMap());
      return null;
    } catch (e) { return "Error adding guide: $e"; }
  }

  Future<String?> _addGuideRest(GuideModel guide) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return "Expired session.";
      final client = _buildHttpClient();
      final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/guides/${guide.id}?key=$_apiKey');
      
      final Map<String, dynamic> f = {};
      guide.toMap().forEach((k, v) {
        if (v is String) f[k] = {'stringValue': v};
        if (v is double) f[k] = {'doubleValue': v};
        if (v is bool) f[k] = {'booleanValue': v};
        if (v is int) f[k] = {'integerValue': v.toString()};
      });

      final res = await client.patch(url, headers: {'Authorization': 'Bearer $idToken'}, body: jsonEncode({'fields': f}));
      return res.statusCode == 200 ? null : "REST Error: ${res.body}";
    } catch (e) { return "Exception adding guide: $e"; }
  }

  Future<List<GuideModel>> getAllGuides() async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getAllGuidesRest();
    }
    try {
      final snapshot = await _firestore.collection('guides').get();
      return snapshot.docs.map((doc) => GuideModel.fromMap(doc.data(), doc.id)).toList();
    } catch (e) { 
      return []; 
    }
  }

  Future<List<GuideModel>> _getAllGuidesRest() async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return [];
      final client = _buildHttpClient();
      final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/guides?key=$_apiKey');
      final res = await client.get(url, headers: {'Authorization': 'Bearer $idToken'});
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final List docs = data['documents'] ?? [];
        return docs.map((d) {
          final id = (d['name'] as String).split('/').last;
          final Map f = d['fields'] ?? {};
          final Map<String, dynamic> flat = {};
          f.forEach((k, v) {
            final val = v.values.first;
            if (v.containsKey('integerValue')) {
              flat[k] = int.parse(val);
            } else if (v.containsKey('doubleValue')) {
              flat[k] = (val as num).toDouble();
            } else {
              flat[k] = val;
            }
          });
          return GuideModel.fromMap(flat, id);
        }).toList();
      }
    } catch (e) { /* ignore */ }
    return [];
  }


  /// ──────────────────────────────────────────────────────────────────────────
  /// New Package System (60+ Packages, Category Search, Offers)
  /// ──────────────────────────────────────────────────────────────────────────

  Future<List<TourPackageModel>> getPackagesByCategory(String category) async {
    final commonOffer = await getGlobalSettings();
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final list = await _getPackagesRest(category: category);
      return list; // Offer logic is handled in getOfferPackages separately or can be integrated here if needed
    }
    try {
      final snapshot = await _firestore.collection('packages').where('category', isEqualTo: category).get();
      return snapshot.docs.map((doc) {
        final p = TourPackageModel.fromMap(doc.data(), doc.id);
        if (commonOffer['active'] == true && p.discountPercentage == 0) {
          return p.copyWith(isOffer: true, discountPercentage: (commonOffer['discount'] as num).toDouble());
        }
        return p;
      }).toList();
    } catch (e) { return []; }
  }

  Future<List<TourPackageModel>> getOfferPackages() async {
    final commonOffer = await getGlobalSettings();
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final list = await _getPackagesRest(isOffer: true);
      // Also include common offers
      if (commonOffer['active'] == true) {
        final all = await _getPackagesRest();
        final extras = all.where((p) => !p.isOffer).map((p) => p.copyWith(isOffer: true, discountPercentage: (commonOffer['discount'] as num).toDouble()));
        return [...list, ...extras];
      }
      return list;
    }
    try {
      final snapshot = await _firestore.collection('packages').where('isOffer', isEqualTo: true).get();
      final list = snapshot.docs.map((doc) => TourPackageModel.fromMap(doc.data(), doc.id)).toList();
      if (commonOffer['active'] == true) {
        final snapshot2 = await _firestore.collection('packages').where('isOffer', isEqualTo: false).get();
        final extras = snapshot2.docs.map((doc) {
          return TourPackageModel.fromMap(doc.data(), doc.id).copyWith(isOffer: true, discountPercentage: (commonOffer['discount'] as num).toDouble());
        });
        return [...list, ...extras];
      }
      return list;
    } catch (e) { return []; }
  }

  Future<List<TourPackageModel>> searchPackages(String query) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getPackagesRest(search: query);
    }
    try {
      final snapshot = await _firestore.collection('packages').get();
      return snapshot.docs
          .map((doc) => TourPackageModel.fromMap(doc.data(), doc.id))
          .where((p) => p.destination.toLowerCase().contains(query.toLowerCase()))
          .toList();
    } catch (e) { return []; }
  }

  /// Get all packages assigned to a specific guide
  Future<List<TourPackageModel>> getPackagesByGuideId(String guideId) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final all = await _getPackagesRest();
      return all.where((p) => p.guideIds.contains(guideId)).toList();
    }
    try {
      final snapshot = await _firestore
          .collection('packages')
          .where('guideIds', arrayContains: guideId)
          .get();
      return snapshot.docs
          .map((doc) => TourPackageModel.fromMap(doc.data(), doc.id))
          .toList();
    } catch (e) {
      return [];
    }
  }

  Future<String?> updatePackage(TourPackageModel pkg) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.windows) {
        return await _updatePackageRest(pkg);
      } else {
        await _firestore.collection('packages').doc(pkg.id).update(pkg.toMap());
        return null;
      }
    } catch (e) { return e.toString(); }
  }

  Future<void> deletePackage(String id) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final token = await _getFreshTokenRest();
      final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/packages/$id?key=$_apiKey');
      await _buildHttpClient().delete(url, headers: {'Authorization': 'Bearer $token'});
    } else {
      await _firestore.collection('packages').doc(id).delete();
    }
  }

  Future<Map<String, dynamic>> getGlobalSettings() async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      try {
        final token = await _getFreshTokenRest();
        final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/settings/common_offer?key=$_apiKey');
        
        final Map<String, String> headers = {};
        if (token != null) {
          headers['Authorization'] = 'Bearer $token';
        }
        
        final res = await _buildHttpClient().get(url, headers: headers);
        if (res.statusCode == 200) {
          if (res.body.trim().startsWith('<')) {
            print("DEBUG: getGlobalSettings detected HTML instead of JSON. Status: ${res.statusCode}");
            print("DEBUG: Response Body Snippet: ${res.body.length > 500 ? res.body.substring(0, 500) : res.body}");
            return {'discount': 0.0, 'active': false};
          }

          final fields = jsonDecode(res.body)['fields'] ?? {};
          return {
            'discount': double.tryParse(fields['discount']?.values.first ?? "0") ?? 0.0,
            'active': fields['active']?.values.first == true,
          };
        }
      } catch (_) {}
      return {'discount': 0.0, 'active': false};
    }
    try {
      final doc = await _firestore.collection('settings').doc('common_offer').get();
      if (doc.exists) return doc.data()!;
    } catch (_) {}
    return {'discount': 0.0, 'active': false};
  }

  Future<void> updateGlobalSettings(double discount, bool active) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final token = await _getFreshTokenRest();
      final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/settings/common_offer?key=$_apiKey');
      await _buildHttpClient().patch(url, headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
        'fields': {
          'discount': {'doubleValue': discount},
          'active': {'booleanValue': active},
        }
      }));
    } else {
      await _firestore.collection('settings').doc('common_offer').set({'discount': discount, 'active': active});
    }
  }

  Future<List<TourPackageModel>> _getPackagesRest({String? category, String? search, bool? isOffer}) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      final client = _buildHttpClient();
      final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/packages?key=$_apiKey');
      
      final Map<String, String> headers = {};
      if (idToken != null) {
        headers['Authorization'] = 'Bearer $idToken';
      }

      final res = await client.get(url, headers: headers);
      
      if (res.statusCode == 200) {
        if (res.body.trim().startsWith('<')) {
          print("DEBUG: _getPackagesRest detected HTML instead of JSON. Status: ${res.statusCode}");
          print("DEBUG: Response Body Snippet: ${res.body.length > 500 ? res.body.substring(0, 500) : res.body}");
          return [];
        }

        final data = jsonDecode(res.body);
        final List docs = data['documents'] ?? [];
        final List<TourPackageModel> list = [];
        for (var d in docs) {
          try {
            final id = (d['name'] as String).split('/').last;
            final Map f = d['fields'] ?? {};
            final Map<String, dynamic> flat = {};
            f.forEach((k, v) {
              if (v.containsKey('stringValue')) flat[k] = v['stringValue'];
              else if (v.containsKey('booleanValue')) flat[k] = v['booleanValue'];
              else if (v.containsKey('doubleValue')) flat[k] = (v['doubleValue'] as num).toDouble();
              else if (v.containsKey('integerValue')) flat[k] = double.tryParse(v['integerValue'].toString()) ?? 0.0;
              else if (v.containsKey('arrayValue')) {
                flat[k] = (v['arrayValue']['values'] as List? ?? []).map((ev) => ev.values.first.toString()).toList();
              }
            });
            list.add(TourPackageModel.fromMap(flat, id));
          } catch (e) {
            print("DEBUG: Skipping corrupted package document: $e");
          }
        }
        
        if (category != null) {
          return list.where((p) => p.category.trim().toLowerCase() == category.trim().toLowerCase()).toList();
        }
        if (search != null && search.isNotEmpty) {
          return list.where((p) => p.destination.toLowerCase().contains(search.toLowerCase())).toList();
        }
        if (isOffer == true) return list.where((p) => p.isOffer).toList();
        return list;
      } else {
        print("DEBUG: _getPackagesRest REST error: ${res.statusCode} - ${res.body}");
      }
    } catch (e) {
      print("DEBUG: Exception in _getPackagesRest: $e");
    }
    return [];
  }

  Future<String?> _updatePackageRest(TourPackageModel pkg) async {
    try {
      final token = await _getFreshTokenRest();
      final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/packages/${pkg.id}?key=$_apiKey');
      final Map<String, dynamic> f = {};
      pkg.toMap().forEach((k, v) {
        if (v is String) f[k] = {'stringValue': v};
        else if (v is bool) f[k] = {'booleanValue': v};
        else if (v is double || v is int) f[k] = {'doubleValue': (v as num).toDouble()};
        else if (v is List) {
          f[k] = {'arrayValue': {'values': v.map((e) => {'stringValue': e.toString()}).toList()}};
        }
      });
      final res = await _buildHttpClient().patch(url, headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({'fields': f}));
      return res.statusCode == 200 ? null : "REST Update Error: ${res.body}";
    } catch (e) { return e.toString(); }
  }

  Future<List<GuideModel>> getGuides() async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getGuidesRest();
    }
    try {
      final snapshot = await _firestore.collection('guides').get();
      return snapshot.docs.map((doc) => GuideModel.fromMap(doc.data(), doc.id)).toList();
    } catch (e) { return []; }
  }

  Future<List<GuideModel>> _getGuidesRest() async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return [];
      final client = _buildHttpClient();
      final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/guides?key=$_apiKey');
      final res = await client.get(url, headers: {'Authorization': 'Bearer $idToken'});
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final List docs = data['documents'] ?? [];
        return docs.map((d) {
          final id = (d['name'] as String).split('/').last;
          final Map f = d['fields'] ?? {};
          final Map<String, dynamic> flat = {};
          f.forEach((k, v) => flat[k] = v.values.first);
          return GuideModel.fromMap(flat, id);
        }).toList();
      }
    } catch (e) { /* ignore */ }
    return [];
  }

  Future<void> updateGuide(GuideModel guide) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      await _addGuideRest(guide);
    } else {
      await _firestore.collection('guides').doc(guide.id).update(guide.toMap());
    }
  }

  Future<void> deleteGuide(String id) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final token = await _getFreshTokenRest();
      await _buildHttpClient().delete(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/guides/$id?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
    } else {
      await _firestore.collection('guides').doc(id).delete();
    }
  }

  Future<bool> seedInitialPackages() async {
    try {
      // 1. Cleanup old seeds to ensure a fresh set of 60
      final token = await _getFreshTokenRest();
      if (defaultTargetPlatform == TargetPlatform.windows) {
        final res = await _buildHttpClient().get(
          Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/packages?key=$_apiKey'),
          headers: {'Authorization': 'Bearer $token'}
        );
        if (res.statusCode == 200) {
          final List docs = jsonDecode(res.body)['documents'] ?? [];
          for (var d in docs) {
            final id = (d['name'] as String).split('/').last;
            if (id.startsWith('SEED_')) {
              await deletePackage(id);
            }
          }
        }
      } else {
        final snap = await _firestore.collection('packages').get();
        for (var doc in snap.docs) {
          if (doc.id.startsWith('SEED_')) {
            await doc.reference.delete();
          }
        }
      }

      print("DEBUG: Old seeds cleared. Starting fresh seed of 60 packages...");

      // 2. Ensure Guides exist
      final List<GuideModel> guides = [
        GuideModel(id: 'GUIDE_1', name: 'Professor Sharma', specialty: 'Industrial Expert', phone: '9876543210', experience: 15),
        GuideModel(id: 'GUIDE_2', name: 'Local Guide Kumar', specialty: 'Heritage & Nature', phone: '9876543211', experience: 10),
        GuideModel(id: 'GUIDE_3', name: 'Grand Host Alex', specialty: 'Luxury Concierge', phone: '9876543212', experience: 12),
        GuideModel(id: 'GUIDE_4', name: 'Sarah Wilson', specialty: 'Family Travel', phone: '9876543213', experience: 8),
        GuideModel(id: 'GUIDE_5', name: 'Marco Polo', specialty: 'International Expert', phone: '9876543214', experience: 20),
      ];

      for (var g in guides) {
        await addGuide(g);
      }

      // 3. Define Seed Data
      final collegeDestinations = [
        'ISRO Space Center', 'HAL Museum', 'Infosys Tech Park', 'TATA Steel Plant', 'BHEL Heavy Industry',
        'Chennai Port Trust', 'Kudankulam Nuclear', 'Neyveli Lignite Mines', 'ONGC Refineries', 'Modern Bread Factory',
        'ACC Cement Works', 'Textile Innovation Hub', 'BioTech Research Park', 'Auto Manufacturing', 'Smart City Command',
        'Robotics & AI Lab', 'Solar Power Park', 'Hydro-Electric Dam', 'Coal India Mines', 'Digital India Expo'
      ];

      final familyDestinations = [
        'Munnar Hill Station', 'Kanyakumari Coast', 'Ooty Queen of Hills', 'Varkala Cliff Beach', 'Mysore Royal Heritage',
        'Hampi Historical Ruins', 'Coorg Coffee Estates', 'Kochi Fort & Harbor', 'Alleppey Houseboat', 'Wayanad Forest Stay',
        'Pondicherry Colony', 'Madurai Meenakshi', 'Rameshwaram Island', 'Thekkady Wildlife', 'Kodaikanal Lake',
        'Athirappilly Falls', 'Ajanta & Ellora', 'Chidambaram Temple', 'Kovalam Beach', 'Yercaud Orange Grove'
      ];

      final leisureDestinations = [
        'Bali Paradise', 'Maldives Private Villa', 'Santorini Sunset', 'Swiss Alps Retreat', 'Dubai Skyline Tour',
        'Mauritius Beach', 'Paris City of Lights', 'Tokyo Zen & Tech', 'London Royal Tour', 'Rome Ancient Wonders',
        'Bora Bora Overwater', 'Fiji Island Escape', 'Phuket Luxury Yacht', 'Seychelles Heaven', 'Amalfi coast Drive',
        'African Safari Lodge', 'Venice Canal Trip', 'Barcelona Gaudí Art', 'Kyoto Authenticity', 'Prague Gothic Castle'
      ];

      final List<Map<String, dynamic>> allSeeds = [];

      // College Seeds
      final collegeImages = [
        'https://images.unsplash.com/photo-1451187580459-43490279c0fa', 'https://images.unsplash.com/photo-1517976487492-5750f3195933',
        'https://images.unsplash.com/photo-1581091226825-a6a2a5aee158', 'https://images.unsplash.com/photo-1504917595217-d4dc5f649776',
        'https://images.unsplash.com/photo-1531297484001-80022131f5a1', 'https://images.unsplash.com/photo-1562774053-701939374585',
        'https://images.unsplash.com/photo-1558449028-b53a39d100fc', 'https://images.unsplash.com/photo-1542744173-8e7e53415bb0',
        'https://images.unsplash.com/photo-1563986768609-322da13575f3', 'https://images.unsplash.com/photo-1550751827-4bd374c3f58b',
        'https://images.unsplash.com/photo-1518770660439-4636190af475', 'https://images.unsplash.com/photo-1485827404703-89b55fcc595e',
        'https://images.unsplash.com/photo-1496247678500-dd299296ca54', 'https://images.unsplash.com/photo-1516321318423-f06f85e504b3',
        'https://images.unsplash.com/photo-1551434678-e076c223a692', 'https://images.unsplash.com/photo-1519389950473-47ba0277781c',
        'https://images.unsplash.com/photo-1581092918056-0c4c3acd3789', 'https://images.unsplash.com/photo-1581092160562-40aa08e78837',
        'https://images.unsplash.com/photo-1581092580497-e0d23cbdf1dc', 'https://images.unsplash.com/photo-1581092795360-fd1ca04f0952'
      ];

      for (int i = 0; i < 20; i++) {
        allSeeds.add({
          'category': 'College',
          'destination': collegeDestinations[i],
          'hotel': 'Academic Inn ${i + 1}',
          'guideNames': [guides[0].name],
          'guideIds': [guides[0].id],
          'transport': 'College AC Coach with Tech support',
          'foodOptions': 'Full Board Student Menu (Veg/Non-Veg)',
          'price': 4500.0 + (i * 150),
          'imageUrl': '${collegeImages[i]}?q=80&w=600&auto=format&fit=crop',
          'description': 'A comprehensive educational tour to ${collegeDestinations[i]} designed for engineering and management students. Includes industrial certification workshops.',
          'itinerary': [
            'Day 1: Arrival, Orientation & Welcome Seminar at the facility',
            'Day 2: Full Day Technical Site Inspection with Principal Engineer Q&A',
            'Day 3: Group Project workshop and interactive technology showcase'
          ],
          'importantPlaces': ['Main Assembly Line', 'Control Tower', 'R&D Innovation Center', 'Quality Lab'],
          'isOffer': i % 5 == 0,
          'discountPercentage': i % 5 == 0 ? 10.0 : 0.0,
          'days': 3 + (i % 2),
          'conditions': ['Valid College ID Required', 'Students only', 'Age: 18-25 preferred'],
        });
      }

      // Family Seeds
      final familyImages = [
        'https://images.unsplash.com/photo-1501785888041-af3ef285b470', 'https://images.unsplash.com/photo-1476514525535-07fb3b4ae5f1',
        'https://images.unsplash.com/photo-1506461883276-594a12b11cf3', 'https://images.unsplash.com/photo-1528127269322-539801943592',
        'https://images.unsplash.com/photo-1464822759023-fed622ff2c3b', 'https://images.unsplash.com/photo-1533587851505-d119e13fa0d7',
        'https://images.unsplash.com/photo-1493246507139-91e8bef99c02', 'https://images.unsplash.com/photo-1433838552652-f9a46b332c40',
        'https://images.unsplash.com/photo-1502675135487-e971002a6adb', 'https://images.unsplash.com/photo-1504280390367-361c6d9f38f4',
        'https://images.unsplash.com/photo-1510797215324-95aa89f43c33', 'https://images.unsplash.com/photo-1475924156734-496f6cac6ec1',
        'https://images.unsplash.com/photo-1500382017468-9049fed747ef', 'https://images.unsplash.com/photo-1470770841072-f978cf4d019e',
        'https://images.unsplash.com/photo-1507525428034-b723cf961d3e', 'https://images.unsplash.com/photo-1519046904884-53103b34b206',
        'https://images.unsplash.com/photo-1501183638710-841dd1904471', 'https://images.unsplash.com/photo-1505228395891-9a51e7e86bf6',
        'https://images.unsplash.com/photo-1509233725247-49e657c54213', 'https://images.unsplash.com/photo-1513002749550-c59d786b8e6c'
      ];

      for (int i = 0; i < 20; i++) {
        allSeeds.add({
          'category': 'Family',
          'destination': familyDestinations[i],
          'hotel': 'Family Spirit Resort & Spa ${i + 1}',
          'guideNames': [guides[i % 2 == 0 ? 1 : 3].name],
          'guideIds': [guides[i % 2 == 0 ? 1 : 3].id],
          'transport': 'AC Tempo Traveler with recliner seats',
          'foodOptions': 'All-Inclusive Family Buffet (Kid Friendly)',
          'price': 8500.0 + (i * 300),
          'imageUrl': '${familyImages[i]}?q=80&w=600&auto=format&fit=crop',
          'description': 'A wonderful vacation to ${familyDestinations[i]} focusing on comfort, heritage, and fun for all age groups. Premium family suites included.',
          'itinerary': [
            'Day 1: Smooth Transfer, Hotel Check-in & Evening Local Cultural Walk',
            'Day 2: Full Day Sightseeing at major historical sites & Parks',
            'Day 3: Fun Day: Amusement park visit or Nature trail',
            'Day 4: Relaxing Boat ride and Souvenir shopping before departure'
          ],
          'importantPlaces': ['Main View Point', 'Local Artifact Museum', 'Traditional Market', 'Family Theme Park'],
          'isOffer': i % 4 == 0,
          'discountPercentage': i % 4 == 0 ? 15.0 : 0.0,
          'days': 4 + (i % 2),
          'conditions': ['Child seats available', 'Suitable for all ages', 'Pet friendly options'],
        });
      }

      // Leisure Seeds
      final leisureImages = [
        'https://images.unsplash.com/photo-1540541338287-41700207dee6', 'https://images.unsplash.com/photo-1571003123894-1f0594d2b5d9',
        'https://images.unsplash.com/photo-1544124499-58912cbddade', 'https://images.unsplash.com/photo-1566073771259-6a8506099945',
        'https://images.unsplash.com/photo-1582719478250-c89cae4df85b', 'https://images.unsplash.com/photo-1561501900-3701fa6a0864',
        'https://images.unsplash.com/photo-1571896349842-33c89424de2d', 'https://images.unsplash.com/photo-1445019980597-93fa8acb246c',
        'https://images.unsplash.com/photo-1520250497591-112f2f40a3f4', 'https://images.unsplash.com/photo-1535827848718-a480c6fb1c39',
        'https://images.unsplash.com/photo-1551882547-ff43c69e5cfd', 'https://images.unsplash.com/photo-1521017432531-fbd92d768814',
        'https://images.unsplash.com/photo-1564501049412-61c2a3083791', 'https://images.unsplash.com/photo-1560200353-ce0a76b1d438',
        'https://images.unsplash.com/photo-1522771739844-6a9f6d5f14af', 'https://images.unsplash.com/photo-1540518614846-7eded433c457',
        'https://images.unsplash.com/photo-1551524559-8af4e6624178', 'https://images.unsplash.com/photo-1529290130-4ca3753253ae',
        'https://images.unsplash.com/photo-1495365200479-c4ed1d392724', 'https://images.unsplash.com/photo-1511739001486-6bfe10ce785f'
      ];

      for (int i = 0; i < 20; i++) {
        allSeeds.add({
          'category': 'Leisure',
          'destination': leisureDestinations[i],
          'hotel': 'Elite Skyline Luxury Spa & Villas ${i + 1}',
          'guideNames': [guides[4].name],
          'guideIds': [guides[4].id],
          'transport': 'Private Chauffeur SUV / Luxury Sedan',
          'foodOptions': 'Signature Fine Dining (7-Course) & Personal Chef',
          'price': 18000.0 + (i * 1200),
          'imageUrl': '${leisureImages[i]}?q=80&w=600&auto=format&fit=crop',
          'description': 'Experience the pinnacle of luxury in ${leisureDestinations[i]}. This curated trip offers the highest level of service, privacy, and curated local experiences.',
          'itinerary': [
            'Day 1: Champagne Welcome, VIP Airport Transfer & Personal Butler Intro',
            'Day 2: Private Guided Exclusive Experience via Yacht or Private Flight',
            'Day 3: Personalized Spa, Relaxation & Fine Dining Experience',
            'Day 4: Local Art & Culture private viewing',
            'Day 5: Sunset Gala Dinner and departure prep'
          ],
          'importantPlaces': ['Exclusive Private Island Access', 'Michelin Star Dining Hub', 'Overwater Infinity Deck', 'Luxury local boutique'],
          'isOffer': i % 6 == 0,
          'discountPercentage': i % 6 == 0 ? 25.0 : 0.0,
          'days': 5 + (i % 3),
          'conditions': ['No kids under 12 preferred', 'Strictly Adult only options available', 'Dress code for dinners'],
        });
      }

      // 4. Batch Create (Optimized with Fixed IDs to prevent bloating)
      print("DEBUG: Syncing 60 packages...");
      for (int i = 0; i < allSeeds.length; i++) {
        final categoryMap = allSeeds[i];
        final catShort = (categoryMap['category'] as String).substring(0, 3).toUpperCase();
        final id = "SEED_${catShort}_$i"; // Fixed ID for easy overwrites
        final pkg = TourPackageModel.fromMap(categoryMap, id);
        await createTourPackage(pkg);
        if (i % 10 == 0) print("DEBUG: Progress: $i/60 synced.");
      }

      print("DEBUG: Seed process completed efficiently.");
      return true;
    } catch (e) {
      print("DEBUG: Seed process failed: $e");
      return false;
    }
  }

  Future<String?> processPayment({
    required String bookingId,
    required String requestId,
    required String packageId,
    required List<String> guideIds,
    required List<String> guideNames,
    required int members,
    required String transport,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _processPaymentRest(bookingId: bookingId, requestId: requestId, packageId: packageId, guideIds: guideIds, guideNames: guideNames, members: members, transport: transport, startDate: startDate, endDate: endDate);
    }
    try {
      final batch = _firestore.batch();
      final uid = _auth.currentUser!.uid;
      final bookingRef = _firestore.collection('bookings').doc(bookingId);
      
      batch.set(bookingRef, {
        'status': 'Confirmed',
        'paymentDate': DateTime.now().toIso8601String(),
        'userId': uid,
        'packageId': packageId,
        'requestId': requestId.isNotEmpty ? requestId : 'None',
        'guideIds': guideIds,
        'guideNames': guideNames,
        'members': members,
        'transport': transport,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
      }, SetOptions(merge: true));

      // Create booking for each guide
      for (int i = 0; i < guideIds.length; i++) {
        final gbId = "GB_${DateTime.now().millisecondsSinceEpoch}_$i";
        batch.set(_firestore.collection('guideBookings').doc(gbId), {
          'id': gbId, 
          'bookingId': bookingId, 
          'guideId': guideIds[i], 
          'startDate': startDate.toIso8601String(), 
          'endDate': endDate.toIso8601String(),
        });
      }

      if (requestId.isNotEmpty) {
        batch.update(_firestore.collection('requests').doc(requestId), {'status': 'Confirmed'});
      }
      
      // Create Revenue/Payment record
      final paymentId = "PAY_${DateTime.now().millisecondsSinceEpoch}";
      final bookingDoc = await bookingRef.get();
      final price = ((bookingDoc.data()?['price'] ?? 0) as num).toDouble();
      
      batch.set(_firestore.collection('payments').doc(paymentId), {
        'id': paymentId,
        'bookingId': bookingId,
        'userId': uid,
        'amount': price * members,
        'paymentDate': DateTime.now().toIso8601String(),
        'paymentStatus': 'Success',
        'method': 'Online',
      });
      
      await batch.commit();

      // Detailed confirmation notice
      await addNotification(NotificationModel(
        id: "NOT_${DateTime.now().millisecondsSinceEpoch}",
        userId: uid,
        message: "Trip Confirmed! Payment received for $packageId. Assigned Guides: ${guideNames.join(', ')}. Details sent to your account.",
        type: 'booking',
        timestamp: DateTime.now(),
      ));

      // Send confirmation email
      try {
        final userDoc = await _firestore.collection('users').doc(uid).get();
        final userEmail = userDoc.data()?['email'] ?? '';
        final userName = userDoc.data()?['name'] ?? 'Traveler';
        if (userEmail.isNotEmpty) {
          final bookingDoc = await _firestore.collection('bookings').doc(bookingId).get();
          final bData = bookingDoc.data() ?? {};
          final destination = (bData['destination'] ?? packageId).toString();
          if (destination == 'Custom' && packageId == 'Custom') {
             // Try to get actual destination from request if booking is generic
             try {
                final reqDoc = await _firestore.collection('requests').doc(requestId).get();
                if (reqDoc.exists) bData['destination'] = reqDoc.data()?['destination'];
             } catch(_) {}
          }
          final finalDestination = bData['destination'] ?? destination;
          final price = ((bData['price'] ?? 0) as num).toDouble();
          
          // Fetch additional package/request details for the email
          String? hotel = bData['hotel'] as String?;
          String? trans = bData['transport'] as String?;
          String? food = bData['foodOptions'] as String?;

          // Fetch Guide Phones
          List<String> guidePhones = [];
          for (var gId in guideIds) {
            try {
              final gDoc = await _firestore.collection('guides').doc(gId).get();
              guidePhones.add(gDoc.data()?['phone'] ?? '');
            } catch(_) { guidePhones.add(''); }
          }

          // If it's a custom request and details are missing from booking, check the request
          if (packageId == 'Custom' && requestId.isNotEmpty && (hotel == null || food == null)) {
             try {
               final reqDoc = await _firestore.collection('requests').doc(requestId).get();
               if (reqDoc.exists) {
                 hotel ??= reqDoc.data()?['hotelPreference'];
                 food ??= reqDoc.data()?['foodPreference'];
                 trans ??= reqDoc.data()?['transportPreference'];
               }
             } catch(_) {}
          } else if (packageId != 'Custom' && packageId.isNotEmpty && (hotel == null || food == null)) {
             try {
               final pkgDoc = await _firestore.collection('packages').doc(packageId).get();
               if (pkgDoc.exists) {
                 hotel ??= pkgDoc.data()?['hotel'];
                 food ??= pkgDoc.data()?['foodOptions'];
                 trans ??= pkgDoc.data()?['transport'];
               }
             } catch(_) {}
          }

          await EmailService().sendBookingConfirmation(
            toEmail: userEmail,
            userName: userName,
            destination: finalDestination,
            startDate: startDate.toLocal().toString().split(' ')[0],
            endDate: endDate.toLocal().toString().split(' ')[0],
            guideNames: guideNames,
            guidePhones: guidePhones,
            members: members,
            totalAmount: price * members,
            bookingId: bookingId,
            hotel: hotel,
            transport: trans,
            foodOptions: food,
          );
        }
      } catch (e) { debugPrint('[Email] Booking confirmation email failed: $e'); }

      return null;
    } catch (e) { return "Payment failed: $e"; }
  }

  Future<String?> _processPaymentRest({required String bookingId, required String requestId, required String packageId, required List<String> guideIds, required List<String> guideNames, required int members, required String transport, required DateTime startDate, required DateTime endDate}) async {
    try {
      final token = await _getFreshTokenRest();
      if (token == null) return "Expired session.";
      final client = _buildHttpClient();
      final String reqIdClean = requestId.isNotEmpty ? requestId : 'None';
      final bUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings/$bookingId?updateMask.fieldPaths=status&updateMask.fieldPaths=paymentDate&updateMask.fieldPaths=userId&updateMask.fieldPaths=packageId&updateMask.fieldPaths=requestId&updateMask.fieldPaths=members&updateMask.fieldPaths=transport&updateMask.fieldPaths=startDate&updateMask.fieldPaths=endDate&updateMask.fieldPaths=guideIds&updateMask.fieldPaths=guideNames&key=$_apiKey';
      
      await client.patch(Uri.parse(bUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
        'fields': {
          'status': {'stringValue': 'Confirmed'},
          'paymentDate': {'stringValue': DateTime.now().toIso8601String()},
          'userId': {'stringValue': _restUid ?? ""},
          'packageId': {'stringValue': packageId},
          'requestId': {'stringValue': reqIdClean},
          'members': {'integerValue': members.toString()},
          'transport': {'stringValue': transport},
          'startDate': {'stringValue': startDate.toIso8601String()},
          'endDate': {'stringValue': endDate.toIso8601String()},
          'guideIds': {'arrayValue': {'values': guideIds.map((e) => {'stringValue': e}).toList()}},
          'guideNames': {'arrayValue': {'values': guideNames.map((e) => {'stringValue': e}).toList()}},
        }
      }));

      for (int i = 0; i < guideIds.length; i++) {
        final gbId = "GB_${DateTime.now().millisecondsSinceEpoch}_$i";
        final gbUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/guideBookings/$gbId?key=$_apiKey';
        await client.patch(Uri.parse(gbUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
          'fields': {
            'id': {'stringValue': gbId}, 'bookingId': {'stringValue': bookingId}, 'guideId': {'stringValue': guideIds[i]},
            'startDate': {'stringValue': startDate.toIso8601String()}, 'endDate': {'stringValue': endDate.toIso8601String()},
          }
        }));
      }

      if (requestId.isNotEmpty) {
        final url = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/requests/$requestId?updateMask.fieldPaths=status&key=$_apiKey';
        await client.patch(Uri.parse(url), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({'fields': {'status': {'stringValue': 'Confirmed'}}}));
      }

      await addNotification(NotificationModel(
        id: "NOT_${DateTime.now().millisecondsSinceEpoch}",
        userId: _restUid ?? "",
        message: "Trip Confirmed! Guides Assigned: ${guideNames.join(', ')}. Details available in your bookings.",
        type: 'booking',
        timestamp: DateTime.now(),
      ));

        // Create Revenue record via REST
        try {
          final payId = "PAY_${DateTime.now().millisecondsSinceEpoch}";
          final pUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/payments/$payId?key=$_apiKey';
          // Need to fetch booking price first
          final bSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings/$bookingId?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
          
          Map<String, dynamic> bookingFields = {};
          double price = 0;
          String bookingUserId = _restUid ?? "";
          if (bSnap.statusCode == 200) {
             bookingFields = jsonDecode(bSnap.body)['fields'] ?? {};
             price = double.tryParse((bookingFields['price']?.values?.first ?? '0').toString()) ?? 0;
             bookingUserId = bookingFields['userId']?['stringValue'] ?? bookingUserId;
          }

          await client.patch(Uri.parse(pUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
            'fields': {
              'id': {'stringValue': payId}, 'bookingId': {'stringValue': bookingId}, 'userId': {'stringValue': bookingUserId},
              'amount': {'doubleValue': price * members}, 'paymentDate': {'stringValue': DateTime.now().toIso8601String()},
              'paymentStatus': {'stringValue': 'Success'}, 'method': {'stringValue': 'Online'},
            }
          }));

          // Send Email via REST context
          if (bookingUserId.isNotEmpty) {
            final uSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/users/$bookingUserId?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
            if (uSnap.statusCode == 200) {
               final uFields = jsonDecode(uSnap.body)['fields'] ?? {};
               final email = uFields['email']?['stringValue'] ?? '';
               final name = uFields['name']?['stringValue'] ?? 'Traveler';
               if (email.isNotEmpty) {
                  // Use captured booking fields for better email details
                  String? hotel = bookingFields['hotel']?['stringValue'];
                  String? trans = bookingFields['transport']?['stringValue'];
                  String? food = bookingFields['foodOptions']?['stringValue'];
                  
                  if (packageId != 'Custom' && packageId.isNotEmpty && (hotel == null || food == null)) {
                    try {
                      final pSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/packages/$packageId?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
                      if (pSnap.statusCode == 200) {
                        final pFields = jsonDecode(pSnap.body)['fields'] ?? {};
                        hotel ??= pFields['hotel']?['stringValue'];
                        trans ??= pFields['transport']?['stringValue'];
                        food ??= pFields['foodOptions']?['stringValue'];
                      }
                    } catch (_) {}
                  } else if (packageId == 'Custom' && requestId.isNotEmpty && (hotel == null || food == null)) {
                     try {
                      final rSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/requests/$requestId?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
                      if (rSnap.statusCode == 200) {
                        final rFields = jsonDecode(rSnap.body)['fields'] ?? {};
                        hotel ??= rFields['hotelPreference']?['stringValue'];
                        trans ??= rFields['transportPreference']?['stringValue'];
                        food ??= rFields['foodPreference']?['stringValue'];
                      }
                    } catch (_) {}
                  }
                  
                  // Fix: Use actual destination from booking fields instead of hardcoded packageId
                  final finalDest = bookingFields['destination']?['stringValue'] ?? packageId;

                  // Fetch Guide Phones via REST
                  List<String> guidePhones = [];
                  for (var gId in guideIds) {
                    try {
                      final gSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/guides/$gId?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
                      if (gSnap.statusCode == 200) {
                        final gFields = jsonDecode(gSnap.body)['fields'] ?? {};
                        guidePhones.add(gFields['phone']?['stringValue'] ?? '');
                      } else { guidePhones.add(''); }
                    } catch(_) { guidePhones.add(''); }
                  }

                  EmailService.setRestToken(token);
                  await EmailService().sendBookingConfirmation(
                    toEmail: email, userName: name, destination: finalDest,
                    startDate: startDate.toLocal().toString().split(' ')[0],
                    endDate: endDate.toLocal().toString().split(' ')[0],
                    guideNames: guideNames, 
                    guidePhones: guidePhones,
                    members: members, totalAmount: price * members,
                    bookingId: bookingId,
                    hotel: hotel,
                    transport: trans,
                    foodOptions: food,
                  );
               }
            }
          }
      } catch (e) { print("[REST Pay] Revenue/Email record failed: $e"); }

      return null;
    } catch (e) { return "REST Payment error: $e"; }
  }

  /// Check if a guide is available during a specific date range
  Future<bool> isGuideAvailable(String guideId, DateTime start, DateTime end) async {
    if (guideId.isEmpty) return true;
    try {
      if (defaultTargetPlatform == TargetPlatform.windows) {
        final token = await _getFreshTokenRest();
        if (token == null) return false;
        final client = _buildHttpClient();
        final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents:runQuery?key=$_apiKey');
        final query = {
          'structuredQuery': {
            'from': [{'collectionId': 'guideBookings'}],
            'where': {
              'fieldFilter': {
                'field': {'fieldPath': 'guideId'},
                'op': 'EQUAL',
                'value': {'stringValue': guideId}
              }
            }
          }
        };
        final res = await client.post(url, headers: {'Authorization': 'Bearer $token'}, body: jsonEncode(query));
        if (res.statusCode == 200) {
          final List results = jsonDecode(res.body);
          for (var r in results) {
            final doc = r['document'];
            if (doc == null) continue;
            final f = doc['fields'] ?? {};
            
            final dStart = _parseRestDateTime(f['startDate']);
            final dEnd = _parseRestDateTime(f['endDate']);
            
            if (dStart == null || dEnd == null) continue;

            // Overlap check: (existingStart <= newEnd) AND (existingEnd >= newStart)
            if (dStart != null && dEnd != null) {
              if (dStart.isBefore(end) || dStart.isAtSameMomentAs(end)) {
                if (dEnd.isAfter(start) || dEnd.isAtSameMomentAs(start)) {
                  return false;
                }
              }
            }
          }
        }
        return true;
      }
      
      final snap = await _firestore.collection('guideBookings').where('guideId', isEqualTo: guideId).get();
      for (var d in snap.docs) {
        final data = d.data();
        final dStart = _parseNativeDateTime(data['startDate']);
        final dEnd = _parseNativeDateTime(data['endDate']);
        
        if (dStart != null && dEnd != null) {
          if (dStart.isBefore(end) || dStart.isAtSameMomentAs(end)) {
            if (dEnd.isAfter(start) || dEnd.isAtSameMomentAs(start)) {
              return false;
            }
          }
        }
      }
      return true;
    } catch (e) { 
      debugPrint("Error checking guide availability: $e");
      return false; 
    }
  }

  DateTime? _parseNativeDateTime(dynamic val) {
    if (val == null) return null;
    if (val is Timestamp) return val.toDate();
    if (val is String) return DateTime.tryParse(val);
    return null;
  }

  DateTime? _parseRestDateTime(dynamic field) {
    if (field == null) return null;
    // REST field is { "stringValue": "..." } or { "timestampValue": "..." }
    final val = field.values.isNotEmpty ? field.values.first.toString() : null;
    if (val == null) return null;
    return DateTime.tryParse(val);
  }

  /// Admin approves a request, assigns a guide and notifies user to pay
  Future<String?> assignGuideAndAcceptRequest(TourRequestModel request, List<String> guideIds, List<String> guideNames, double price) async {
    try {
      final bookingId = "BK_${DateTime.now().millisecondsSinceEpoch}";
      if (defaultTargetPlatform == TargetPlatform.windows) {
        final token = await _getFreshTokenRest();
        if (token == null) return "Expired session.";
        final client = _buildHttpClient();

        final bUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings/$bookingId?key=$_apiKey';
        await client.patch(Uri.parse(bUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
          'fields': {
            'id': {'stringValue': bookingId}, 'userId': {'stringValue': request.userId}, 'requestId': {'stringValue': request.id},
            'packageId': {'stringValue': 'Custom'}, 
            'guideIds': {'arrayValue': {'values': guideIds.map((id) => {'stringValue': id}).toList()}},
            'guideNames': {'arrayValue': {'values': guideNames.map((name) => {'stringValue': name}).toList()}},
            'destination': {'stringValue': request.destination}, 'price': {'doubleValue': price},
            'members': {'integerValue': request.members.toString()}, 'transport': {'stringValue': request.transportPreference},
            'hotel': {'stringValue': request.hotelPreference}, 'foodOptions': {'stringValue': request.foodPreference},
            'startDate': {'stringValue': request.startDate.toIso8601String()}, 'endDate': {'stringValue': request.endDate.toIso8601String()},
            'durationDays': {'integerValue': request.durationDays.toString()},
            'status': {'stringValue': 'Awaiting Payment'}, 'bookingDate': {'stringValue': DateTime.now().toIso8601String()},
          }
        }));

        // Record Guide Bookings via REST for availability checking
        for (var gId in guideIds) {
          final gbId = "GB_${DateTime.now().millisecondsSinceEpoch}_$gId";
          final gbUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/guideBookings/$gbId?key=$_apiKey';
          await client.patch(Uri.parse(gbUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
            'fields': {
              'guideId': {'stringValue': gId},
              'bookingId': {'stringValue': bookingId},
              'startDate': {'stringValue': request.startDate.toIso8601String()},
              'endDate': {'stringValue': request.endDate.toIso8601String()},
            }
          }));
        }

        final rUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/requests/${request.id}?updateMask.fieldPaths=status&key=$_apiKey';
        await client.patch(Uri.parse(rUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({'fields': {'status': {'stringValue': 'Accepted'}}}));

        await addNotification(NotificationModel(
          id: "NOT_${DateTime.now().millisecondsSinceEpoch}",
          userId: request.userId,
          message: "Your trip to ${request.destination} is approved! Please complete the payment to confirm.",
          type: 'status',
          timestamp: DateTime.now(),
        ));

        // Send approval email via REST context
        try {
          final uSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/users/${request.userId}?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
          if (uSnap.statusCode == 200) {
            final uFields = jsonDecode(uSnap.body)['fields'] ?? {};
            final email = uFields['email']?['stringValue'] ?? '';
            final name = uFields['name']?['stringValue'] ?? 'Traveler';
            if (email.isNotEmpty) {
              // Fetch Guide Phones via REST
              List<String> guidePhones = [];
              for (var gId in guideIds) {
                try {
                  final gSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/guides/$gId?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
                  if (gSnap.statusCode == 200) {
                    final gFields = jsonDecode(gSnap.body)['fields'] ?? {};
                    guidePhones.add(gFields['phone']?['stringValue'] ?? '');
                  } else { guidePhones.add(''); }
                } catch(_) { guidePhones.add(''); }
              }

              EmailService.setRestToken(token);
              await EmailService().sendRequestApproval(
                toEmail: email,
                userName: name,
                destination: request.destination,
                startDate: request.startDate.toLocal().toString().split(' ')[0],
                endDate: request.endDate.toLocal().toString().split(' ')[0],
                guideNames: guideNames,
                guidePhones: guidePhones,
                pricePerPerson: price,
                members: request.members,
              );
            }
          }
        } catch (e) {
          debugPrint('[REST Email] Request approval email failed: $e');
        }

        return null;
      }

      final batch = _firestore.batch();
      batch.set(_firestore.collection('bookings').doc(bookingId), {
        'id': bookingId, 'userId': request.userId, 'requestId': request.id, 'packageId': 'Custom',
        'guideIds': guideIds, 'guideNames': guideNames, 'members': request.members, 'transport': request.transportPreference,
        'hotel': request.hotelPreference, 'foodOptions': request.foodPreference,
        'destination': request.destination, 'price': price, 'durationDays': request.durationDays,
        'startDate': request.startDate.toIso8601String(), 'endDate': request.endDate.toIso8601String(),
        'status': 'Awaiting Payment', 'bookingDate': DateTime.now().toIso8601String(),
      });

      // Record Guide Bookings natively for availability checking
      for (var gId in guideIds) {
        final gbId = "GB_${DateTime.now().millisecondsSinceEpoch}_$gId";
        batch.set(_firestore.collection('guideBookings').doc(gbId), {
          'guideId': gId,
          'bookingId': bookingId,
          'startDate': request.startDate.toIso8601String(),
          'endDate': request.endDate.toIso8601String(),
        });
      }
      batch.update(_firestore.collection('requests').doc(request.id), {'status': 'Accepted'});
      await batch.commit();

      await addNotification(NotificationModel(
        id: "NOT_${DateTime.now().millisecondsSinceEpoch}",
        userId: request.userId,
        message: "Your trip request to ${request.destination} is approved! Proceed to pay and confirm.",
        type: 'status',
        timestamp: DateTime.now(),
      ));

      // Send approval email
      try {
        final userDoc = await _firestore.collection('users').doc(request.userId).get();
        final userEmail = userDoc.data()?['email'] ?? '';
        final userName = userDoc.data()?['name'] ?? 'Traveler';
        if (userEmail.isNotEmpty) {
          // Fetch Guide Phones natively
          List<String> guidePhones = [];
          for (var gId in guideIds) {
            try {
              final gDoc = await _firestore.collection('guides').doc(gId).get();
              guidePhones.add(gDoc.data()?['phone'] ?? '');
            } catch(_) { guidePhones.add(''); }
          }

          await EmailService().sendRequestApproval(
            toEmail: userEmail,
            userName: userName,
            destination: request.destination,
            startDate: request.startDate.toLocal().toString().split(' ')[0],
            endDate: request.endDate.toLocal().toString().split(' ')[0],
            guideNames: guideNames,
            guidePhones: guidePhones,
            pricePerPerson: price,
            members: request.members,
          );
        }
      } catch (e) { debugPrint('[Email] Request approval email failed: $e'); }

      return null;
    } catch (e) { return e.toString(); }
  }

  Future<String?> rejectWithSuggestions(String requestId, String userId, String suggestions) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.windows) {
        final token = await _getFreshTokenRest();
        final client = _buildHttpClient();
        
        // 1. Update status and adminFeedback
        final rUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/requests/$requestId?updateMask.fieldPaths=status&updateMask.fieldPaths=adminFeedback&key=$_apiKey';
        await client.patch(Uri.parse(rUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
          'fields': {
            'status': {'stringValue': 'Rejected'},
            'adminFeedback': {'stringValue': suggestions}
          }
        }));

        // 2. Add notification
        await addNotification(NotificationModel(
          id: "NOT_${DateTime.now().millisecondsSinceEpoch}",
          userId: userId,
          message: "Trip Request Update: Regretfully, guides are unavailable. Suggested dates: $suggestions",
          type: 'status',
          timestamp: DateTime.now(),
        ));

        // 3. Send email via REST context
        try {
          final uSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/users/$userId?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
          final rSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/requests/$requestId?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
          
          if (uSnap.statusCode == 200) {
            final uFields = jsonDecode(uSnap.body)['fields'] ?? {};
            final email = uFields['email']?['stringValue'] ?? '';
            final name = uFields['name']?['stringValue'] ?? 'Traveler';
            
            String destination = 'requested trip';
            if (rSnap.statusCode == 200) {
              destination = jsonDecode(rSnap.body)['fields']?['destination']?['stringValue'] ?? destination;
            }

            if (email.isNotEmpty) {
              EmailService.setRestToken(token);
              await EmailService().sendRequestRejection(toEmail: email, userName: name, destination: destination, suggestions: suggestions);
            }
          }
        } catch(e) { debugPrint('[REST Email] Rejection email failed: $e'); }
        
        return null;
      }
      await _firestore.collection('requests').doc(requestId).update({
        'status': 'Rejected',
        'adminFeedback': suggestions,
      });
      await addNotification(NotificationModel(
        id: "NOT_${DateTime.now().millisecondsSinceEpoch}",
        userId: userId,
        message: "Trip Request Update: Regretfully, guides are unavailable. Suggested dates: $suggestions",
        type: 'status',
        timestamp: DateTime.now(),
      ));

      // Send rejection email (Native)
      try {
        final userDoc = await _firestore.collection('users').doc(userId).get();
        final userEmail = userDoc.data()?['email'] ?? '';
        final userName = userDoc.data()?['name'] ?? 'Traveler';
        final reqDoc = await _firestore.collection('requests').doc(requestId).get();
        final destination = reqDoc.data()?['destination'] ?? 'requested trip';

        if (userEmail.isNotEmpty) {
          await EmailService().sendRequestRejection(toEmail: userEmail, userName: userName, destination: destination, suggestions: suggestions);
        }
      } catch (e) { debugPrint('[Email] Rejection email failed: $e'); }

      return null;
    } catch (e) { return e.toString(); }
  }

  Future<void> addNotification(NotificationModel notify) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final token = await _getFreshTokenRest();
      final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/notifications?key=$_apiKey');
      final Map<String, dynamic> f = {};
      notify.toMap().forEach((k, v) { if (v is String) f[k] = {'stringValue': v}; if (v is bool) f[k] = {'booleanValue': v}; });
      await _buildHttpClient().post(url, headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({'fields': f}));
    } else {
      await _firestore.collection('notifications').add(notify.toMap());
    }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Date Change and Cancellation Flow
  // ──────────────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>?> getBookingById(String bookingId) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.windows) {
        final token = await _getFreshTokenRest();
        final url = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings/$bookingId?key=$_apiKey';
        final res = await _buildHttpClient().get(Uri.parse(url), headers: {'Authorization': 'Bearer $token'});
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          final f = data['fields'] ?? {};
          final result = <String, dynamic>{'id': bookingId};
          f.forEach((k, v) => result[k] = v.values.first);
          return result;
        }
        return null;
      }
      final doc = await _firestore.collection('bookings').doc(bookingId).get();
      return doc.exists ? doc.data() : null;
    } catch (e) { return null; }
  }

  Future<Map<String, dynamic>?> getBookingByRequestId(String requestId) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.windows) {
        final token = await _getFreshTokenRest();
        final url = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents:runQuery?key=$_apiKey';
        final res = await _buildHttpClient().post(
          Uri.parse(url),
          headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
          body: jsonEncode({
            'structuredQuery': {
              'from': [{'collectionId': 'bookings'}],
              'where': {
                'fieldFilter': {
                  'field': {'fieldPath': 'requestId'},
                  'op': 'EQUAL',
                  'value': {'stringValue': requestId}
                }
              },
              'limit': 1
            }
          })
        );
        if (res.statusCode == 200) {
          final results = jsonDecode(res.body);
          if (results != null && results is List && results.isNotEmpty && results[0].containsKey('document')) {
            final doc = results[0]['document'];
            final docId = (doc['name'] as String).split('/').last;
            final flat = _flattenRestDocument(doc);
            flat['id'] = docId;
            return flat;
          }
        }
        return null;
      }
      final snap = await _firestore.collection('bookings').where('requestId', isEqualTo: requestId).limit(1).get();
      return snap.docs.isNotEmpty ? {...snap.docs.first.data(), 'id': snap.docs.first.id} : null;
    } catch (e) { return null; }
  }

  Future<String?> cancelBooking(String bookingId, [String? requestId, String? packageId]) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.windows) {
        return await _cancelBookingRest(bookingId, requestId, packageId);
      }

      final batch = _firestore.batch();
      batch.update(_firestore.collection('bookings').doc(bookingId), {'status': 'Cancelled'});
      
      if (requestId != null && requestId.isNotEmpty) {
        batch.update(_firestore.collection('requests').doc(requestId), {'status': 'Cancelled'});
      }
      if (packageId != null && packageId.isNotEmpty && packageId != 'Custom') {
        batch.update(_firestore.collection('packages').doc(packageId), {'status': 'Cancelled'});
      }

      
      // Refund Processing (90% refund, 10% reduction)
      final paySnap = await _firestore.collection('payments').where('bookingId', isEqualTo: bookingId).get();
      for (var d in paySnap.docs) {
        if (d.data()['paymentStatus'] == 'Success') {
          double paidAmount = ((d.data()['amount'] ?? 0) as num).toDouble();
          batch.update(d.reference, {
            'paymentStatus': 'Refunded',
            'refundAmount': paidAmount * 0.9,
          });
        }
      }

      await batch.commit();

      await addNotification(NotificationModel(
        id: "NOT_${DateTime.now().millisecondsSinceEpoch}", 
        userId: currentUserId ?? "", 
        message: "Trip successfully cancelled.", 
        type: "status", 
        timestamp: DateTime.now()
      ));

      // Send cancellation email
      try {
        final bSnap = await _firestore.collection('bookings').doc(bookingId).get();
        final uid = bSnap.data()?['userId'] ?? '';
        final destination = bSnap.data()?['destination'] ?? 'Trip';
        final userDoc = await _firestore.collection('users').doc(uid).get();
        final email = userDoc.data()?['email'] ?? '';
        final name = userDoc.data()?['name'] ?? 'Traveler';
        if (email.isNotEmpty) {
          await EmailService().sendCancellationConfirmation(toEmail: email, userName: name, destination: destination);
        }
      } catch (e) { debugPrint('[Email] Cancellation email failed: $e'); }

      return null;
    } catch (e) { return e.toString(); }
  }

  Future<String?> requestDateChange(String bookingId, DateTime newStart, DateTime newEnd) async {
    try {
      final updates = {
        'status': 'Date Change Requested',
        'requestedStartDate': newStart.toIso8601String(),
        'requestedEndDate': newEnd.toIso8601String(),
      };

      if (defaultTargetPlatform == TargetPlatform.windows) {
        final token = await _getFreshTokenRest();
        final client = _buildHttpClient();
        final url = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings/$bookingId?updateMask.fieldPaths=status&updateMask.fieldPaths=requestedStartDate&updateMask.fieldPaths=requestedEndDate&key=$_apiKey';
        await client.patch(Uri.parse(url), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
          'fields': {
            'status': {'stringValue': 'Date Change Requested'},
            'requestedStartDate': {'stringValue': newStart.toIso8601String()},
            'requestedEndDate': {'stringValue': newEnd.toIso8601String()},
          }
        }));
      } else {
        await _firestore.collection('bookings').doc(bookingId).update(updates);
      }
      return null;
    } catch (e) { return e.toString(); }
  }

  Future<String?> approveDateChange(String bookingId, List<String> guideIds, List<String> guideNames, DateTime newStart, DateTime newEnd) async {
    try {
      final booking = await getBookingById(bookingId);
      if (booking == null) return "Booking not found.";

      final isPaid = booking['status'] == 'Confirmed';
      final newStatus = isPaid ? 'Confirmed' : 'Accepted';

      if (defaultTargetPlatform == TargetPlatform.windows) {
        final token = await _getFreshTokenRest();
        final client = _buildHttpClient();

        // 1. Update Booking
        final bUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings/$bookingId?updateMask.fieldPaths=status&updateMask.fieldPaths=startDate&updateMask.fieldPaths=endDate&updateMask.fieldPaths=guideIds&updateMask.fieldPaths=guideNames&key=$_apiKey';
        await client.patch(Uri.parse(bUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
          'fields': {
            'status': {'stringValue': newStatus},
            'startDate': {'stringValue': newStart.toIso8601String()},
            'endDate': {'stringValue': newEnd.toIso8601String()},
            'guideIds': {'arrayValue': {'values': guideIds.map((id) => {'stringValue': id}).toList()}},
            'guideNames': {'arrayValue': {'values': guideNames.map((n) => {'stringValue': n}).toList()}},
          }
        }));

        // 2. Book guides for new dates (simplified: skipping delete old for now in REST)
        for (int i = 0; i < guideIds.length; i++) {
          final gbId = "GB_NEW_${DateTime.now().millisecondsSinceEpoch}_$i";
          final gbUrl = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/guideBookings/$gbId?key=$_apiKey';
          await client.patch(Uri.parse(gbUrl), headers: {'Authorization': 'Bearer $token'}, body: jsonEncode({
            'fields': {
              'id': {'stringValue': gbId}, 'bookingId': {'stringValue': bookingId}, 'guideId': {'stringValue': guideIds[i]},
              'startDate': {'stringValue': newStart.toIso8601String()}, 'endDate': {'stringValue': newEnd.toIso8601String()},
            }
          }));
        }

        // 3. Send approval email via REST context
        try {
          final uid = booking['userId'] ?? '';
          final uSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/users/$uid?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
          if (uSnap.statusCode == 200) {
            final uFields = jsonDecode(uSnap.body)['fields'] ?? {};
            final email = uFields['email']?['stringValue'] ?? '';
            final name = uFields['name']?['stringValue'] ?? 'Traveler';
            if (email.isNotEmpty) {
              // Fetch Guide Phones via REST
              List<String> guidePhones = [];
              for (var gId in guideIds) {
                try {
                  final gSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/guides/$gId?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
                  if (gSnap.statusCode == 200) {
                    final gFields = jsonDecode(gSnap.body)['fields'] ?? {};
                    guidePhones.add(gFields['phone']?['stringValue'] ?? '');
                  } else { guidePhones.add(''); }
                } catch(_) { guidePhones.add(''); }
              }

              EmailService.setRestToken(token);
              await EmailService().sendDateChangeApproval(
                toEmail: email,
                userName: name,
                destination: booking['destination'] ?? 'Trip',
                newStartDate: newStart.toLocal().toString().split(' ')[0],
                newEndDate: newEnd.toLocal().toString().split(' ')[0],
                guideNames: guideNames,
                guidePhones: guidePhones,
              );
            }
          }
        } catch (e) {
          debugPrint('[REST Email] Date change email failed: $e');
        }

        return null;
      }

      final batch = _firestore.batch();
      
      // Release old guides
      final oldGbs = await _firestore.collection('guideBookings').where('bookingId', isEqualTo: bookingId).get();
      for (var doc in oldGbs.docs) batch.delete(doc.reference);

      // Book new guides
      for (int i = 0; i < guideIds.length; i++) {
        final gbId = "GB_CHG_${DateTime.now().millisecondsSinceEpoch}_$i";
        batch.set(_firestore.collection('guideBookings').doc(gbId), {
          'id': gbId, 'bookingId': bookingId, 'guideId': guideIds[i],
          'startDate': newStart.toIso8601String(), 'endDate': newEnd.toIso8601String(),
        });
      }

      // Update Booking
      batch.update(_firestore.collection('bookings').doc(bookingId), {
        'status': newStatus,
        'startDate': newStart.toIso8601String(),
        'endDate': newEnd.toIso8601String(),
        'guideIds': guideIds,
        'guideNames': guideNames,
      });

      await batch.commit();
      
      await addNotification(NotificationModel(
        id: "NOT_${DateTime.now().millisecondsSinceEpoch}",
        userId: booking['userId'],
        message: "Your trip date change to ${newStart.day}/${newStart.month} has been Approved!",
        type: 'status',
        timestamp: DateTime.now(),
      ));

      // Send date change approval email
      try {
        final uid = booking['userId'] ?? '';
        final userDoc = await _firestore.collection('users').doc(uid).get();
        final email = userDoc.data()?['email'] ?? '';
        final name = userDoc.data()?['name'] ?? 'Traveler';
        if (email.isNotEmpty) {
          // Fetch Guide Phones natively
          List<String> guidePhones = [];
          for (var gId in guideIds) {
            try {
              final gDoc = await _firestore.collection('guides').doc(gId).get();
              guidePhones.add(gDoc.data()?['phone'] ?? '');
            } catch(_) { guidePhones.add(''); }
          }

          await EmailService().sendDateChangeApproval(
            toEmail: email,
            userName: name,
            destination: booking['destination'] ?? 'Trip',
            newStartDate: newStart.toLocal().toString().split(' ')[0],
            newEndDate: newEnd.toLocal().toString().split(' ')[0],
            guideNames: guideNames,
            guidePhones: guidePhones,
          );
        }
      } catch (e) { debugPrint('[Email] Date change approval email failed: $e'); }

      return null;
    } catch (e) { return e.toString(); }
  }

  Stream<List<NotificationModel>> getNotificationsStream(String userId) {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return Stream.periodic(const Duration(seconds: 30)).asyncMap((_) async {
        final token = await _getFreshTokenRest();
        final client = _buildHttpClient();
        final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents:runQuery?key=$_apiKey');
        final query = {'structuredQuery': {'from': [{'collectionId': 'notifications'}], 'where': {'fieldFilter': {'field': {'fieldPath': 'userId'}, 'op': 'EQUAL', 'value': {'stringValue': userId}}}, 'orderBy': [{'field': {'fieldPath': 'timestamp'}, 'direction': 'DESCENDING'}]}};
        final res = await client.post(url, headers: {'Authorization': 'Bearer $token'}, body: jsonEncode(query));
        if (res.statusCode == 200) {
          final List results = jsonDecode(res.body);
          return results.map((r) {
            final doc = r['document']; if (doc == null) return null;
            final Map f = doc['fields'] ?? {}; final Map<String, dynamic> flat = {};
            f.forEach((k, v) => flat[k] = v.values.first);
            return NotificationModel.fromMap(flat, (doc['name'] as String).split('/').last);
          }).whereType<NotificationModel>().toList();
        }
        return [];
      });
    }
    return _firestore.collection('notifications').where('userId', isEqualTo: userId).orderBy('timestamp', descending: true).snapshots().map((snap) => snap.docs.map((d) => NotificationModel.fromMap(d.data(), d.id)).toList());
  }

  Future<Map<String, int>> getDashboardStats(String userId, String role) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final token = await _getFreshTokenRest();
      final client = _buildHttpClient();
      if (role == 'Admin') {
        final u = await _fetchCountRest(client, token!, 'users');
        final r = await _fetchCountRest(client, token, 'requests');
        final p = await _fetchCountRest(client, token, 'packages');
        final b = await _fetchCountRest(client, token, 'bookings', filterField: 'status', filterValues: ['Accepted', 'Confirmed', 'Awaiting Payment']);
        return {'Total Users': u, 'Total Requests': r, 'Packages For All': p, 'Active Bookings': b};
      } else {
        final r = await _fetchCountRest(client, token!, 'requests', filterField: 'userId', filterValue: userId);
        final active = await _fetchCountRest(client, token, 'bookings', filterField: 'userId', filterValue: userId, filterValues: ['Accepted', 'Confirmed', 'Awaiting Payment']);
        final completed = await _fetchCountRest(client, token, 'bookings', filterField: 'userId', filterValue: userId, filterValues: ['Completed']);
        return {'My Requests': r, 'My Bookings': active + completed, 'Active Trips': active, 'Completed Trips': completed};
      }
    }
    try {
      if (role == 'Admin') {
        final users = await _firestore.collection('users').get();
        final requests = await _firestore.collection('requests').get();
        final packages = await _firestore.collection('packages').get();
        final bookings = await _firestore.collection('bookings').where('status', whereIn: ['Accepted', 'Confirmed', 'Awaiting Payment']).get();
        return {'Total Users': users.docs.length, 'Total Requests': requests.docs.length, 'Packages For All': packages.docs.length, 'Active Bookings': bookings.docs.length};
      } else {
        final requests = await _firestore.collection('requests').where('userId', isEqualTo: userId).get();
        final bookings = await _firestore.collection('bookings').where('userId', isEqualTo: userId).get();
        int active = bookings.docs.where((d) => ['Accepted', 'Confirmed', 'Awaiting Payment'].contains(d.data()['status'])).length;
        int completed = bookings.docs.where((d) => d.data()['status'] == 'Completed').length;
        return {'My Requests': requests.docs.length, 'My Bookings': bookings.docs.length, 'Active Trips': active, 'Completed Trips': completed};
      }
    } catch (e) { return {}; }
  }

  Future<int> _fetchCountRest(http.Client client, String token, String col, {String? filterField, String? filterValue, List<String>? filterValues}) async {
    final res = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/$col?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
    if (res.statusCode == 200) {
      final List docs = jsonDecode(res.body)['documents'] ?? [];
      if (filterField == null) return docs.length;
      return docs.where((d) {
        final fields = d['fields'] ?? {}; final val = fields[filterField]?.values?.first;
        if (filterValues != null) return filterValues.contains(val);
        return val == filterValue;
      }).length;
    }
    return 0;
  }

  Future<List<Map<String, dynamic>>> getAllBookings() async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final token = await _getFreshTokenRest();
      final res = await _buildHttpClient().get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings?key=$_apiKey'), headers: {'Authorization': 'Bearer $token'});
      if (res.statusCode == 200) {
        final List docs = jsonDecode(res.body)['documents'] ?? [];
        return docs.map((d) => _flattenRestDocument(d)).toList();
      }
      return [];
    }
    try {
      final snapshot = await _firestore.collection('bookings').get();
      return snapshot.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList();
    } catch (e) { return []; }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Module: Auth Error Formatting (Standard)
  // ──────────────────────────────────────────────────────────────────────────
  // [Internal help already present in file 1187-1236]

  // ──────────────────────────────────────────────────────────────────────────
  // Admin Stats (for new AdminPanelScreen dashboard)
  // ──────────────────────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> getAdminStats(String uid) async {
    try {
      if (defaultTargetPlatform == TargetPlatform.windows) {
        final token = await _getFreshTokenRest();
        if (token == null) return {};
        final client = _buildHttpClient();
        Future<int> countCol(String col) async {
          final res = await client.get(
            Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/$col?key=$_apiKey'),
            headers: {'Authorization': 'Bearer $token'},
          );
          if (res.statusCode == 200) {
            return ((jsonDecode(res.body)['documents'] as List?) ?? []).length;
          }
          return 0;
        }
        final pkgs = await countCol('packages');
        final guides = await countCol('guides');
        final bookings = await countCol('bookings');
        final payRes = await client.get(
          Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/payments?key=$_apiKey'),
          headers: {'Authorization': 'Bearer $token'},
        );
        double revenue = 0;
        if (payRes.statusCode == 200) {
          final docs = (jsonDecode(payRes.body)['documents'] as List?) ?? [];
          for (var d in docs) {
            final f = d['fields'] ?? {};
            final ps = (f['paymentStatus']?.values?.first ?? '').toString();
            if (ps == 'Success') {
              final amt = double.tryParse((f['amount']?.values?.first ?? '0').toString()) ?? 0;
              revenue += amt;
            }
          }
        }
        return {'packages': pkgs, 'guides': guides, 'bookings': bookings, 'revenue': revenue};
      }
      final pkgs = (await _firestore.collection('packages').get()).docs.length;
      final guides = (await _firestore.collection('guides').get()).docs.length;
      final bookings = (await _firestore.collection('bookings').get()).docs.length;
      final paySnap = await _firestore.collection('payments').get();
      double revenue = 0;
      for (var d in paySnap.docs) {
        if (d.data()['paymentStatus'] == 'Success') {
          revenue += ((d.data()['amount'] ?? 0) as num).toDouble();
        }
      }
      return {'packages': pkgs, 'guides': guides, 'bookings': bookings, 'revenue': revenue};
    } catch (e) { return {}; }
  }

  // ──────────────────────────────────────────────────────────────────────────
  // Get All Payments (Admin Payment Monitoring)
  // ──────────────────────────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getAllPayments() async {
    try {
      if (defaultTargetPlatform == TargetPlatform.windows) {
        final token = await _getFreshTokenRest();
        if (token == null) return [];
        final res = await _buildHttpClient().get(
          Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/payments?key=$_apiKey'),
          headers: {'Authorization': 'Bearer $token'},
        );
        if (res.statusCode == 200) {
          final docs = (jsonDecode(res.body)['documents'] as List?) ?? [];
          return docs.map<Map<String, dynamic>>((d) {
            final Map<dynamic, dynamic> f = (d['fields'] ?? {}) as Map;
            final Map<String, dynamic> flat = {'id': (d['name'] as String).split('/').last};
            f.forEach((k, v) {
              if (v is Map) {
                if (v.containsKey('stringValue')) flat[k.toString()] = v['stringValue'];
                else if (v.containsKey('doubleValue')) flat[k.toString()] = v['doubleValue'];
                else if (v.containsKey('integerValue')) flat[k.toString()] = double.tryParse(v['integerValue'].toString()) ?? 0.0;
                else if (v.containsKey('booleanValue')) flat[k.toString()] = v['booleanValue'];
                else flat[k.toString()] = v.values.first;
              }
            });
            return flat;
          }).toList();
        }
        return [];
      }
      final snap = await _firestore.collection('payments').get();
      return snap.docs.map((d) => <String, dynamic>{...d.data(), 'id': d.id}).toList();
    } catch (e) { return []; }
  }

  /// Update booking status (Admin side)
  Future<String?> updateBookingStatus(String bookingId, String newStatus) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _updateBookingStatusRest(bookingId, newStatus);
    }
    try {
      await _firestore.collection('bookings').doc(bookingId).update({'status': newStatus});
      
      // Auto-trigger emails for certain status changes
      if (newStatus == 'Cancelled') {
        try {
          final bSnap = await _firestore.collection('bookings').doc(bookingId).get();
          final uid = bSnap.data()?['userId'] ?? '';
          final dest = bSnap.data()?['destination'] ?? 'Trip';
          final userDoc = await _firestore.collection('users').doc(uid).get();
          final email = userDoc.data()?['email'] ?? '';
          final name = userDoc.data()?['name'] ?? 'Traveler';
          if (email.isNotEmpty) {
            await EmailService().sendCancellationConfirmation(toEmail: email, userName: name, destination: dest);
          }
        } catch (_) {}
      }
      return null;
    } catch (e) {
      return "Error updating status: $e";
    }
  }

  /// REST bridge for updating booking status
  Future<String?> _updateBookingStatusRest(String bookingId, String newStatus) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return "User session expired.";

      final client = _buildHttpClient();
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings/$bookingId?updateMask.fieldPaths=status&key=$_apiKey'
      );

      final body = jsonEncode({
        'fields': {
          'status': {'stringValue': newStatus}
        }
      });

      final response = await client.patch(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: body,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        // Trigger emails for critical status changes
        if (newStatus == 'Cancelled') {
           try {
             final bSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/bookings/$bookingId?key=$_apiKey'), headers: {'Authorization': 'Bearer $idToken'});
             if (bSnap.statusCode == 200) {
               final bFields = jsonDecode(bSnap.body)['fields'] ?? {};
               final uid = bFields['userId']?['stringValue'] ?? '';
               final dest = bFields['destination']?['stringValue'] ?? 'Trip';
               if (uid.isNotEmpty) {
                 final uSnap = await client.get(Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/users/$uid?key=$_apiKey'), headers: {'Authorization': 'Bearer $idToken'});
                 if (uSnap.statusCode == 200) {
                   final uFields = jsonDecode(uSnap.body)['fields'] ?? {};
                   final email = uFields['email']?['stringValue'] ?? '';
                   final name = uFields['name']?['stringValue'] ?? 'Traveler';
                   if (email.isNotEmpty) {
                     EmailService.setRestToken(idToken);
                     await EmailService().sendCancellationConfirmation(toEmail: email, userName: name, destination: dest);
                   }
                 }
               }
             }
           } catch(_) {}
        }
        return null;
      }
      return "REST Status Update Error: ${response.body}";
    } catch (e) {
      return "Exception updating status: $e";
    }
  }

  /// Update tour request status (Admin side)
  Future<String?> updateTourRequestStatus(String requestId, String newStatus) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _updateTourRequestStatusRest(requestId, newStatus);
    }
    try {
      await _firestore.collection('requests').doc(requestId).update({'status': newStatus});
      return null;
    } catch (e) {
      return "Error updating status: $e";
    }
  }

  /// REST bridge for updating tour request status
  Future<String?> _updateTourRequestStatusRest(String requestId, String newStatus) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return "User session expired.";

      final client = _buildHttpClient();
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/requests/$requestId?updateMask.fieldPaths=status&key=$_apiKey'
      );

      final body = jsonEncode({
        'fields': {
          'status': {'stringValue': newStatus}
        }
      });

      final response = await client.patch(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: body,
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) return null;
      return "REST Request Status Update Error: ${response.body}";
    } catch (e) {
      return "Exception updating request status: $e";
    }
  }
  /// Fetch a map of userId -> name for all users in the system (Admin only)
  Future<Map<String, String>> getUserNamesMap() async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _getUserNamesMapRest();
    }
    try {
      final snapshot = await _firestore.collection('users').get().timeout(const Duration(seconds: 10));
      return { for (var d in snapshot.docs) d.id : (d.data()['name'] ?? 'Unknown Traveler') };
    } catch (e) {
      return {};
    }
  }

  /// REST bridge for fetching all user names with Pagination support
  Future<Map<String, String>> _getUserNamesMapRest() async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return {};
      final client = _buildHttpClient();
      final Map<String, String> userMap = {};
      String? pageToken;

      do {
        final urlStr = 'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/users?key=$_apiKey' 
                       + (pageToken != null ? '&pageToken=$pageToken' : '');
        final res = await client.get(Uri.parse(urlStr), headers: {'Authorization': 'Bearer $idToken'});
        
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body);
          final List docs = data['documents'] ?? [];
          for (var d in docs) {
            final flat = _flattenRestDocument(d);
            final id = flat['id'] ?? '';
            // Resilient name lookup: check common field names
            final name = flat['name'] ?? flat['username'] ?? flat['fullname'] ?? flat['displayname'] ?? 'Unknown Traveler';
            if (id.isNotEmpty) userMap[id] = name;
          }
          pageToken = data['nextPageToken'];
        } else {
          pageToken = null; // Stop on error
        }
      } while (pageToken != null);

      return userMap;
    } catch (e) { /* ignore */ }
    return {};
  }

  /// Update user profile data (e.g., name, phone, address)
  Future<String?> updateUserProfile(UserModel user) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      return await _updateUserProfileRest(user);
    }
    try {
      await _firestore.collection('users').doc(user.uid).update(user.toMap());
      return null;
    } catch (e) {
      return "Profile Update Error: $e";
    }
  }

  /// REST bridge for updating user profile
  Future<String?> _updateUserProfileRest(UserModel user) async {
    try {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return "User session expired.";

      final client = _buildHttpClient();
      final url = Uri.parse(
        'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/users/${user.uid}?updateMask.fieldPaths=name&updateMask.fieldPaths=phoneNumber&updateMask.fieldPaths=address&key=$_apiKey'
      );

      final Map<String, dynamic> f = {
        'name': {'stringValue': user.name},
        'phoneNumber': {'stringValue': user.phoneNumber},
        'address': {'stringValue': user.address},
      };

      final response = await client.patch(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode({'fields': f}),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) return null;
      return "REST Profile Update Error: ${response.body}";
    } catch (e) {
      return "Exception updating profile: $e";
    }
  }

  /// Get a single user profile by ID
  Future<Map<String, dynamic>?> getUserById(String uid) async {
    if (defaultTargetPlatform == TargetPlatform.windows) {
      final String? idToken = await _getFreshTokenRest();
      if (idToken == null) return null;
      final client = _buildHttpClient();
      final url = Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/users/$uid?key=$_apiKey');
      final res = await client.get(url, headers: {'Authorization': 'Bearer $idToken'});
      if (res.statusCode == 200) {
        return _flattenRestDocument(jsonDecode(res.body));
      }
      return null;
    }
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      return doc.exists ? {...doc.data()!, 'id': doc.id} : null;
    } catch (e) { return null; }
  }

  /// Robust utility to flatten Firestore REST documents
  Map<String, dynamic> _flattenRestDocument(dynamic doc) {
    if (doc == null) return {};
    final Map<String, dynamic> flat = {};
    
    // Preservation for diagnostics
    flat['_raw'] = doc;

    // Extract technical ID from resource name
    if (doc.containsKey('name')) {
      final resourceName = doc['name'] as String;
      flat['id'] = resourceName.split('/').last;
    }

    final Map<String, dynamic> fields = doc['fields'] ?? {};
    fields.forEach((key, val) {
      if (val is! Map) return;
      
      dynamic processedValue;
      if (val.containsKey('stringValue')) {
        processedValue = val['stringValue'];
      } else if (val.containsKey('integerValue')) {
        processedValue = int.tryParse(val['integerValue'].toString()) ?? 0;
      } else if (val.containsKey('doubleValue')) {
        processedValue = (val['doubleValue'] as num).toDouble();
      } else if (val.containsKey('booleanValue')) {
        processedValue = val['booleanValue'];
      } else if (val.containsKey('timestampValue')) {
        processedValue = val['timestampValue'];
      } else if (val.containsKey('arrayValue')) {
        final List values = val['arrayValue']['values'] ?? [];
        processedValue = values.map((v) => v is Map && v.isNotEmpty ? v.values.first : null).where((e) => e != null).toList();
      } else if (val.containsKey('mapValue')) {
        processedValue = _flattenRestDocument(val['mapValue']);
      } else if (val.containsKey('nullValue')) {
        processedValue = null;
      }

      // 1. Save original key
      flat[key] = processedValue;
      
      // 2. Normalize common keys to lowercase to fix casing issues
      final lowerKey = key.toLowerCase();
      if (lowerKey != key) {
        flat[lowerKey] = processedValue;
      }

      // 3. Handle common aliases for mission-critical fields
      if (lowerKey == 'uid' || lowerKey == 'userid') {
        flat['userId'] = processedValue;
      }
      if (lowerKey == 'username' || lowerKey == 'displayname' || lowerKey == 'fullname') {
        flat['name'] = processedValue;
      }
      if (lowerKey == 'startdate' || lowerKey == 'tripstart') {
        flat['startDate'] = processedValue;
      }
      if (lowerKey == 'enddate' || lowerKey == 'tripend') {
        flat['endDate'] = processedValue;
      }
      if (lowerKey == 'packageid' || lowerKey == 'pkgid') {
        flat['packageId'] = processedValue;
      }
    });

    return flat;
  }
}
