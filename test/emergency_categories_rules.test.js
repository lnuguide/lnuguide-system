'use strict';

const fs = require('fs');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc } = require('firebase/firestore');

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-lnu', firestore: { rules: fs.readFileSync(process.argv[2], 'utf8') },
  });
  try {
    await env.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, 'staff/g@example.com'), { uid: 'g', active: true, role: 'guidance_personnel' });
      await setDoc(doc(db, 'students', 's'), { status: 'verified', studentId: 'ID1', fullName: 'Student One' });
      await setDoc(doc(db, 'students', 'pending'), { status: 'pending', studentId: 'ID2', fullName: 'Pending Student' });
      await setDoc(doc(db, 'emergencyReports', 'legacy'), {
        studentUid: 's', studentName: 'Student One', studentId: 'ID1',
        category: 'Emotional Distress', description: 'Existing report', status: 'new', followUpNote: '',
      });
    });
    const student = env.authenticatedContext('s', { role: 'student' }).firestore();
    const pending = env.authenticatedContext('pending', { role: 'student' }).firestore();
    const guidance = env.authenticatedContext('g', { role: 'guidance', email: 'g@example.com' }).firestore();
    const categories = [
      'Bullying or Cyberbullying', 'Academic Stress or Burnout',
      'Mental Health or Emotional Crisis', 'Family or Personal Problems',
      'Peer Conflict or Harassment', 'Discrimination or Unfair Treatment',
      'Campus Safety Concerns', 'Threats, Violence, or Abuse',
      'Other Urgent Student Concerns',
    ];
    const report = (category) => ({
      studentUid: 's', studentName: 'Student One', studentId: 'ID1',
      category, description: 'A valid description', status: 'new', followUpNote: '',
    });
    for (const [index, category] of categories.entries()) {
      await assertSucceeds(setDoc(doc(student, 'emergencyReports', `new-${index}`), report(category)));
    }
    await assertFails(setDoc(doc(student, 'emergencyReports', 'bad'), report('Unrecognized category')));
    await assertFails(setDoc(doc(pending, 'emergencyReports', 'pending'), report(categories[0])));
    await assertSucceeds(setDoc(doc(student, 'emergencyReports', 'old-client'), report('Other Urgent Incidents')));
    await assertSucceeds(getDoc(doc(student, 'emergencyReports', 'legacy')));
    await assertSucceeds(updateDoc(doc(guidance, 'emergencyReports', 'legacy'), {
      status: 'in_review', followUpNote: 'Reviewed', updatedBy: 'g@example.com', priority: 'urgent',
    }));
    await assertFails(updateDoc(doc(student, 'emergencyReports', 'legacy'), { priority: 'normal' }));
    await assertFails(updateDoc(doc(guidance, 'emergencyReports', 'legacy'), {
      status: 'in_review', followUpNote: '', updatedBy: 'g@example.com', priority: 'invalid',
    }));
    console.log('Emergency category and legacy compatibility rules passed.');
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => { console.error(error); process.exitCode = 1; });
