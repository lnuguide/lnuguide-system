const fs = require('fs');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const {
  doc, getDoc, setDoc, updateDoc, deleteDoc, deleteField, writeBatch, serverTimestamp,
} = require('firebase/firestore');

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-lnu',
    firestore: {
      rules: fs.readFileSync(process.argv[2], 'utf8'),
      host: '127.0.0.1',
      port: 8080,
    },
  });
  try {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, 'staff/guidance@gmail.com'), { uid: 'guidance', active: true, role: 'guidance_personnel' });
      await setDoc(doc(db, 'staff/other@gmail.com'), { uid: 'guidance-two', active: true, role: 'guidance_personnel' });
    });
    const first = env.authenticatedContext('student-one', {
      role: 'student', email: 'one@gmail.com',
    }).firestore();
    const second = env.authenticatedContext('student-two', {
      role: 'student', email: 'two@gmail.com',
    }).firestore();
    const guidance = env.authenticatedContext('guidance', {
      role: 'guidance', email: 'guidance@gmail.com',
    }).firestore();
    const otherGuidance = env.authenticatedContext('guidance-two', {
      role: 'guidance', email: 'other@gmail.com',
    }).firestore();
    function profile(id, email) {
      return {
        studentId: id, fullName: 'Sample Student', email,
        contactNumber: '09171234567', college: 'College',
        program: 'Program', yearLevel: 5, status: 'notSubmitted',
        createdAt: serverTimestamp(), updatedAt: serverTimestamp(),
      };
    }
    function create(db, uid, id, email) {
      const batch = writeBatch(db);
      batch.set(doc(db, 'studentIds', id), { uid });
      batch.set(doc(db, 'students', uid), profile(id, email));
      return batch.commit();
    }
    await assertFails(setDoc(doc(first, 'studentIds', 'UNLINKED'), {
      uid: 'student-one',
    }));
    await assertSucceeds(create(first, 'student-one', 'ID-ONE', 'one@gmail.com'));
    await assertSucceeds(updateDoc(doc(first, 'students', 'student-one'), {
      college: 'Custom College of Student Studies', updatedAt: serverTimestamp(),
    }));
    const savedCollege = (await getDoc(doc(first, 'students', 'student-one'))).data().college;
    if (savedCollege !== 'Custom College of Student Studies') {
      throw new Error('The student-entered college was not saved.');
    }
    await assertFails(create(second, 'student-two', 'ID-ONE', 'two@gmail.com'));
    await assertSucceeds(create(second, 'student-two', 'ID-TWO', 'two@gmail.com'));
    await assertFails(getDoc(doc(second, 'students', 'student-one')));
    const guidanceProfile = {
      fullName: 'Guidance Person', employeeId: 'G-1', contactNumber: '',
      position: 'Counselor', photoBase64: '', updatedAt: serverTimestamp(),
    };
    await assertSucceeds(setDoc(doc(guidance, 'guidanceProfiles', 'guidance'), guidanceProfile));
    await assertSucceeds(getDoc(doc(guidance, 'guidanceProfiles', 'guidance')));
    await assertFails(getDoc(doc(otherGuidance, 'guidanceProfiles', 'guidance')));
    await assertFails(setDoc(doc(first, 'guidanceProfiles', 'student-one'), guidanceProfile));
    await assertFails(updateDoc(doc(guidance, 'guidanceProfiles', 'guidance'), {
      role: 'admin', updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(otherGuidance, 'guidanceProfiles', 'guidance'), {
      fullName: 'Other Person', updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(getDoc(doc(guidance, 'students', 'student-one')));
    await assertFails(deleteDoc(doc(first, 'studentIds', 'ID-ONE')));
    function upload(db, uid, fileName, dataBase64 = 'YWJj') {
      const batch = writeBatch(db);
      batch.set(doc(db, 'studentLoads', uid), {
        dataBase64, fileName, updatedAt: serverTimestamp(),
      });
      batch.update(doc(db, 'students', uid), {
        status: 'pending', submittedAt: serverTimestamp(), loadFileName: fileName,
        rejectionReason: deleteField(), reviewedBy: deleteField(), reviewedAt: deleteField(),
        updatedAt: serverTimestamp(),
      });
      return batch.commit();
    }
    function uploadChunked(db, uid, fileName, size, omitLast = false) {
      const encoded = Buffer.alloc(size, 65).toString('base64');
      const count = Math.ceil(encoded.length / 900000);
      const ref = doc(db, 'studentLoads', uid);
      const batch = writeBatch(db);
      for (let i = 0; i < count; i++) {
        if (omitLast && i === count - 1) continue;
        batch.set(doc(db, 'studentLoads', uid, 'chunks', String(i)), {
          dataBase64: encoded.slice(i * 900000, (i + 1) * 900000),
          updatedAt: serverTimestamp(),
        });
      }
      for (let i = count; i < 8; i++) {
        batch.delete(doc(db, 'studentLoads', uid, 'chunks', String(i)));
      }
      batch.set(ref, {
        fileName, sizeBytes: size, chunkCount: count, encodedLength: encoded.length,
        updatedAt: serverTimestamp(),
      });
      batch.update(doc(db, 'students', uid), {
        status: 'pending', submittedAt: serverTimestamp(), loadFileName: fileName,
        rejectionReason: deleteField(), reviewedBy: deleteField(), reviewedAt: deleteField(),
        updatedAt: serverTimestamp(),
      });
      return batch.commit();
    }
    await assertFails(updateDoc(doc(first, 'students', 'student-one'), {
      status: 'pending', submittedAt: serverTimestamp(), loadFileName: 'load.pdf',
    }));
    await assertFails(setDoc(doc(first, 'studentLoads', 'student-one'), {
      dataBase64: 'YWJj', fileName: 'load.pdf', updatedAt: serverTimestamp(),
    }));
    await assertFails(upload(first, 'student-one', 'load.exe'));
    await assertFails(upload(first, 'student-one', 'load.jpg', 'a'.repeat(887469)));
    await assertFails(upload(second, 'student-one', 'load.jpg'));
    await assertSucceeds(upload(first, 'student-one', 'load.JPG'));
    await assertSucceeds(getDoc(doc(first, 'studentLoads', 'student-one')));
    await assertSucceeds(getDoc(doc(guidance, 'studentLoads', 'student-one')));
    await assertFails(getDoc(doc(second, 'studentLoads', 'student-one')));
    await assertFails(upload(first, 'student-one', 'replace.jpg'));
    await assertFails(updateDoc(doc(first, 'students', 'student-one'), {
      status: 'verified',
    }));
    await assertFails(deleteDoc(doc(first, 'studentIds', 'ID-ONE')));
    await assertSucceeds(updateDoc(doc(guidance, 'students', 'student-one'), {
      status: 'rejected', rejectionReason: 'Please upload a clearer document',
      reviewedBy: 'guidance@gmail.com', reviewedAt: serverTimestamp(),
    }));
    await assertFails(uploadChunked(first, 'student-one', 'corrected.png', 1000000, true));
    await assertFails(uploadChunked(first, 'student-one', 'corrected.png', 5242881));
    await assertSucceeds(uploadChunked(first, 'student-one', 'corrected.PDF', 5242880));
    await assertSucceeds(getDoc(doc(first, 'studentLoads', 'student-one', 'chunks', '7')));
    await assertSucceeds(getDoc(doc(guidance, 'studentLoads', 'student-one', 'chunks', '0')));
    await assertFails(getDoc(doc(second, 'studentLoads', 'student-one', 'chunks', '0')));
    await assertFails(updateDoc(doc(second, 'studentLoads', 'student-one', 'chunks', '0'), {
      dataBase64: 'YWJj', updatedAt: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(guidance, 'students', 'student-one'), {
      status: 'rejected', rejectionReason: 'Replace document',
      reviewedBy: 'guidance@gmail.com', reviewedAt: serverTimestamp(),
    }));
    await assertSucceeds(uploadChunked(first, 'student-one', 'corrected.png', 100));
    if ((await getDoc(doc(first, 'studentLoads', 'student-one', 'chunks', '7'))).exists()) {
      throw new Error('Old upload chunks were not removed.');
    }
    await assertSucceeds(updateDoc(doc(guidance, 'students', 'student-one'), {
      status: 'verified', reviewedBy: 'guidance@gmail.com',
      reviewedAt: serverTimestamp(),
    }));
    await assertSucceeds(updateDoc(doc(first, 'students', 'student-one'), {
      fullName: 'Updated Student', contactNumber: '09171234568',
      homeAddress: 'Updated address', dateOfBirth: new Date('2000-01-01T00:00:00Z'),
      updatedAt: serverTimestamp(),
    }));
    const updated = (await getDoc(doc(first, 'students', 'student-one'))).data();
    if (updated.status !== 'verified' || updated.studentId !== 'ID-ONE' ||
        updated.reviewedBy !== 'guidance@gmail.com' || updated.loadFileName !== 'corrected.png') {
      throw new Error('Editing personal details changed enrollment verification');
    }
    await assertFails(updateDoc(doc(first, 'students', 'student-one'), {
      fullName: 'Updated Student', status: 'rejected', updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(first, 'students', 'student-one'), {
      studentId: 'OTHER', updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(second, 'students', 'student-one'), {
      fullName: 'Other Student', updatedAt: serverTimestamp(),
    }));
    await assertFails(updateDoc(doc(first, 'students', 'student-one'), {
      dateOfBirth: new Date('2999-01-01T00:00:00Z'), updatedAt: serverTimestamp(),
    }));
    await assertFails(deleteDoc(doc(first, 'studentIds', 'ID-ONE')));
    await assertFails(upload(first, 'student-one', 'after-approval.jpg'));
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await updateDoc(doc(db, 'students', 'student-two'), {
        status: 'pending', qrFileName: 'old.png', submittedAt: new Date(),
      });
      await setDoc(doc(db, 'qrUploads', 'student-two'), { fileName: 'old.png' });
    });
    await assertFails(updateDoc(doc(guidance, 'students', 'student-two'), {
      status: 'verified', reviewedBy: 'guidance@gmail.com', reviewedAt: serverTimestamp(),
    }));
    await assertSucceeds(upload(second, 'student-two', 'legacy.pdf'));
    const migrated = (await getDoc(doc(second, 'students', 'student-two'))).data();
    if (migrated.qrFileName !== 'old.png' || migrated.status !== 'pending') {
      throw new Error('Legacy enrollment was not preserved during upload.');
    }
    await assertFails(getDoc(doc(first, 'qrUploads', 'student-two')));
    await assertSucceeds(getDoc(doc(guidance, 'qrUploads', 'student-two')));
    await assertFails(setDoc(doc(second, 'qrUploads', 'student-two'), { fileName: 'new.png' }));
    await assertSucceeds(updateDoc(doc(guidance, 'students', 'student-two'), {
      status: 'verified', reviewedBy: 'guidance@gmail.com', reviewedAt: serverTimestamp(),
    }));

    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, 'studentLoads', 'student-two'), {
        dataBase64: 'JVBERi0xLjQ=', fileName: 'previous.pdf', updatedAt: new Date(),
      });
      await updateDoc(doc(db, 'students', 'student-two'), {
        status: 'pending', loadFileName: 'previous.pdf',
      });
    });
    await assertSucceeds(getDoc(doc(second, 'studentLoads', 'student-two')));
    await assertSucceeds(getDoc(doc(guidance, 'studentLoads', 'student-two')));
    await assertSucceeds(updateDoc(doc(guidance, 'students', 'student-two'), {
      status: 'verified', reviewedBy: 'guidance@gmail.com', reviewedAt: serverTimestamp(),
    }));

    // ID changes are allowed only while the profile is editable.
    await env.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'students', 'student-two'), {
        status: 'notSubmitted',
      });
    });
    let batch = writeBatch(second);
    batch.set(doc(second, 'studentIds', 'ID-NEW'), { uid: 'student-two' });
    batch.update(doc(second, 'students', 'student-two'), {
      studentId: 'ID-NEW', updatedAt: serverTimestamp(),
    });
    await assertFails(batch.commit());

    batch = writeBatch(second);
    batch.delete(doc(second, 'studentIds', 'ID-TWO'));
    batch.set(doc(second, 'studentIds', 'ID-NEW'), { uid: 'student-two' });
    batch.update(doc(second, 'students', 'student-two'), {
      studentId: 'ID-NEW', updatedAt: serverTimestamp(),
    });
    await assertSucceeds(batch.commit());
    console.log('Onboarding and student isolation rules passed.');
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
