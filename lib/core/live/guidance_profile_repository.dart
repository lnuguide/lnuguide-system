import 'package:cloud_firestore/cloud_firestore.dart';

class GuidanceProfile {
  const GuidanceProfile({
    required this.fullName,
    required this.employeeId,
    required this.contactNumber,
    required this.position,
    required this.photoBase64,
  });

  final String fullName;
  final String employeeId;
  final String contactNumber;
  final String position;
  final String photoBase64;

  factory GuidanceProfile.fromMap(Map<String, dynamic> data) => GuidanceProfile(
    fullName: data['fullName'] as String,
    employeeId: data['employeeId'] as String,
    contactNumber: data['contactNumber'] as String,
    position: data['position'] as String,
    photoBase64: data['photoBase64'] as String,
  );
}

abstract class GuidanceProfileRepository {
  static GuidanceProfileRepository instance =
      FirestoreGuidanceProfileRepository();
  Stream<GuidanceProfile?> watch(String uid);
  Future<void> save(String uid, GuidanceProfile profile);
}

class FirestoreGuidanceProfileRepository implements GuidanceProfileRepository {
  @override
  Stream<GuidanceProfile?> watch(String uid) => FirebaseFirestore.instance
      .collection('guidanceProfiles')
      .doc(uid)
      .snapshots()
      .map(
        (snapshot) =>
            snapshot.exists ? GuidanceProfile.fromMap(snapshot.data()!) : null,
      );

  @override
  Future<void> save(String uid, GuidanceProfile profile) =>
      FirebaseFirestore.instance.collection('guidanceProfiles').doc(uid).set({
        'fullName': profile.fullName,
        'employeeId': profile.employeeId,
        'contactNumber': profile.contactNumber,
        'position': profile.position,
        'photoBase64': profile.photoBase64,
        'updatedAt': FieldValue.serverTimestamp(),
      });
}
