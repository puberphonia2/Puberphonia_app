const functions = require("firebase-functions");
const admin = require("firebase-admin");
admin.initializeApp();

/**
 * Callable Firebase Cloud Function to create a Hospital and its primary Hospital Admin atomically.
 * Verifies caller is an active Super Admin before provisioning.
 */
exports.createHospitalWithAdmin = functions.https.onCall(async (data, context) => {
  // 1. Verify caller is authenticated
  if (!context.auth) {
    throw new functions.https.HttpsError(
      "unauthenticated",
      "The function must be called while authenticated."
    );
  }

  const callerUid = context.auth.uid;
  const callerDoc = await admin.firestore().collection("users").doc(callerUid).get();

  // 2. Verify caller is active Super Admin
  if (!callerDoc.exists) {
    throw new functions.https.HttpsError(
      "permission-denied",
      "Caller profile not found."
    );
  }

  const callerData = callerDoc.data();
  const isSuperAdminRole = callerData.role === "superAdmin" || callerData.role === "super_admin";
  const isActiveStatus = callerData.status === "active" || callerData.isActive === true;

  if (!isSuperAdminRole || !isActiveStatus) {
    throw new functions.https.HttpsError(
      "permission-denied",
      "Only active Super Admins are authorized to create hospitals and provision admin accounts."
    );
  }

  const {
    hospitalName,
    hospitalCode,
    hospitalEmail,
    contactNumber,
    address,
    city,
    state,
    country,
    hospitalStatus,
    adminFullName,
    adminEmail,
    adminPassword,
  } = data;

  if (!hospitalName || !hospitalCode || !adminFullName || !adminEmail || !adminPassword) {
    throw new functions.https.HttpsError(
      "invalid-argument",
      "hospitalName, hospitalCode, adminFullName, adminEmail, and adminPassword are required."
    );
  }

  const normalizedCode = hospitalCode.trim().toUpperCase();

  // 3. Verify hospital code is unique
  const codeQuery = await admin
    .firestore()
    .collection("hospitals")
    .where("hospitalCode", "==", normalizedCode)
    .get();

  if (!codeQuery.empty) {
    throw new functions.https.HttpsError(
      "already-exists",
      `Hospital code "${normalizedCode}" is already in use by another facility.`
    );
  }

  let userRecord;
  try {
    // 4. Create Firebase Auth user
    userRecord = await admin.auth().createUser({
      email: adminEmail.trim(),
      password: adminPassword,
      displayName: adminFullName.trim(),
      phoneNumber: contactNumber ? contactNumber.trim() : undefined,
    });

    const newAdminUid = userRecord.uid;

    // 5. Create hospital document ref
    const hospitalDocRef = admin.firestore().collection("hospitals").doc();
    const finalHospitalId = hospitalDocRef.id;

    const hospitalData = {
      id: finalHospitalId,
      name: hospitalName.trim(),
      hospitalCode: normalizedCode,
      contactEmail: hospitalEmail ? hospitalEmail.trim() : adminEmail.trim(),
      email: hospitalEmail ? hospitalEmail.trim() : adminEmail.trim(),
      contactPhone: contactNumber ? contactNumber.trim() : null,
      contactNumber: contactNumber ? contactNumber.trim() : null,
      address: address ? address.trim() : null,
      city: city ? city.trim() : null,
      state: state ? state.trim() : null,
      country: country ? country.trim() : null,
      status: hospitalStatus || "active",
      adminUid: newAdminUid,
      adminUids: [newAdminUid],
      createdBy: callerUid,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };

    const adminProfileData = {
      uid: newAdminUid,
      displayName: adminFullName.trim(),
      email: adminEmail.trim(),
      phoneNumber: contactNumber ? contactNumber.trim() : null,
      role: "admin",
      hospitalId: finalHospitalId,
      status: "active",
      createdBy: callerUid,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };

    // 6. Commit Firestore atomic batch write
    const batch = admin.firestore().batch();
    batch.set(hospitalDocRef, hospitalData);
    batch.set(admin.firestore().collection("users").doc(newAdminUid), adminProfileData);

    await batch.commit();

    return {
      success: true,
      hospitalId: finalHospitalId,
      adminUid: newAdminUid,
      message: `Hospital "${hospitalName}" and Admin "${adminFullName}" created successfully.`,
    };
  } catch (error) {
    console.error("Error creating Hospital with Admin:", error);
    // Rollback: delete Auth user if Firestore batch write failed
    if (userRecord && userRecord.uid) {
      try {
        await admin.auth().deleteUser(userRecord.uid);
        console.log(`Rollback successful: Deleted Auth user ${userRecord.uid}`);
      } catch (cleanupErr) {
        console.error("Rollback cleanup failed:", cleanupErr);
      }
    }
    throw new functions.https.HttpsError("internal", error.message);
  }
});

/**
 * Callable Firebase Cloud Function to create a standalone Hospital Admin user securely.
 */
exports.createHospitalAdmin = functions.https.onCall(async (data, context) => {
  if (!context.auth) {
    throw new functions.https.HttpsError("unauthenticated", "Must be called while authenticated.");
  }

  const callerUid = context.auth.uid;
  const callerDoc = await admin.firestore().collection("users").doc(callerUid).get();

  if (!callerDoc.exists || (callerDoc.data().role !== "superAdmin" && callerDoc.data().role !== "super_admin")) {
    throw new functions.https.HttpsError("permission-denied", "Unauthorized caller.");
  }

  const { email, password, displayName, phoneNumber, hospitalId } = data;

  if (!email || !password || !displayName || !hospitalId) {
    throw new functions.https.HttpsError("invalid-argument", "Missing required fields.");
  }

  const hospitalDoc = await admin.firestore().collection("hospitals").doc(hospitalId).get();
  if (!hospitalDoc.exists) {
    throw new functions.https.HttpsError("not-found", "The specified hospitalId does not exist.");
  }

  try {
    const userRecord = await admin.auth().createUser({
      email: email.trim(),
      password: password,
      displayName: displayName.trim(),
      phoneNumber: phoneNumber ? phoneNumber.trim() : undefined,
    });

    const newUid = userRecord.uid;

    await admin.firestore().collection("users").doc(newUid).set({
      uid: newUid,
      email: email.trim(),
      displayName: displayName.trim(),
      phoneNumber: phoneNumber ? phoneNumber.trim() : null,
      role: "admin",
      hospitalId: hospitalId,
      status: "active",
      createdBy: callerUid,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    await admin.firestore().collection("hospitals").doc(hospitalId).update({
      adminUid: newUid,
      adminUids: admin.firestore.FieldValue.arrayUnion(newUid),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    return {
      success: true,
      uid: newUid,
      message: `Hospital Admin created successfully for ${hospitalDoc.data().name}`,
    };
  } catch (error) {
    console.error("Error creating Hospital Admin:", error);
    throw new functions.https.HttpsError("internal", error.message);
  }
});
