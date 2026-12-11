'use strict';

const fs = require('fs');
const assert = require('node:assert/strict');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const {
  collection, doc, getDoc, getDocs, query, where, setDoc, updateDoc, deleteDoc,
  runTransaction, serverTimestamp,
} = require('firebase/firestore');
const { saveFormResponse } = require('../web/api/_form_responses');
const { publishForm } = require('../web/api/_form_publication');
const { createFormResponseHandler } = require('../web/api/_form_response_handler');
const { publishAssessment } = require('../web/api/_assessment_publication');
const { publishEvaluation } = require('../web/api/_evaluation_publication');
const { changeFormState } = require('../web/api/_form_lifecycle');
const { updateFormDeadline } = require('../web/api/_form_deadline');

async function main() {
  const env = await initializeTestEnvironment({
    projectId: 'demo-lnu',
    firestore: { rules: fs.readFileSync(process.argv[2], 'utf8') },
  });
  try {
    await env.clearFirestore();
    await env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      const collectionRef = (path) => ({
        doc: (id) => ref(`${path}/${id}`),
      });
      const ref = (path) => ({
        path,
        collection: (name) => collectionRef(`${path}/${name}`),
      });
      const db = {
        collection: collectionRef,
        runTransaction: (callback) => runTransaction(firestore, (transaction) =>
          callback({
            get: async (target) => {
              const snapshot = await transaction.get(doc(firestore, target.path));
              return { exists: snapshot.exists(), data: () => snapshot.data() };
            },
            set: (target, value) => transaction.set(doc(firestore, target.path), value),
            update: (target, value) => transaction.update(doc(firestore, target.path), value),
          })),
      };
      await setDoc(doc(firestore, 'students/s1'), { status: 'verified', yearLevel: 1, college: 'Education' });
      await setDoc(doc(firestore, 'students/s2'), { status: 'verified', yearLevel: 2, college: 'Education' });
      await setDoc(doc(firestore, 'students/s4'), { status: 'verified', yearLevel: 1, college: 'Sciences' });
      await setDoc(doc(firestore, 'forms/f1'), { published: true, kind: 'assessment', version: 1 });
      await setDoc(doc(firestore, 'forms/f1/versions/1'), {
        number: 1, eligibleYears: [1], startAt: 100, deadlineAt: 200, scoringEnabled: false,
        questions: [{ id: 'q1', type: 'shortAnswer', required: true }],
      });
      const args = {
        db, user: { uid: 's1', role: 'student' }, formId: 'f1', versionNumber: 1,
        answers: { q1: 'My response' }, submit: true, now: () => 150, serverTimestamp,
      };
      await setDoc(doc(firestore, 'assessmentDrafts/live'), {
        title: 'Live assessment', description: '', instructions: '', archived: false,
        questions: [{ prompt: 'Why?', type: 'shortAnswer', required: true, choices: '' }],
      });
      await setDoc(doc(firestore, 'evaluationDrafts/live'), {
        title: 'Live evaluation', instructor: 'Teacher', teacherCode: 'T1', subject: 'Subject',
        subjectCode: 'S1', department: 'Department', assignedDepartment: 'Education', eligibleYears: [1], archived: false,
        structuredQuestions: [{ prompt: 'Rate', type: 'linearScale', required: true, choices: '' }],
      });
      await setDoc(doc(firestore, 'teacherDirectory/T1'), {
        code: 'T1', name: 'Teacher', department: 'Department',
        subjects: { S1: 'Subject' }, deleted: false,
      });
      const publishArgs = { db, draftId: 'live', expectedVersion: 0,
        eligibleYears: [1], startAt: 100, deadlineAt: 200, now: () => 150, serverTimestamp };
      await publishAssessment(publishArgs);
      await publishEvaluation(publishArgs);
      for (const submit of [false, true]) {
        await assert.rejects(saveFormResponse({ ...args, user: { uid: 's4', role: 'student' },
          formId: 'e_live', answers: { q1: 4 }, submit }), /department/);
        await assert.rejects(saveFormResponse({ ...args, formId: 'e1',
          answers: { q1: 'answer' }, submit }));
      }
      for (const [formId, answer] of [['a_live', 'Actual answer'], ['e_live', 4]]) {
        await saveFormResponse({ ...args, formId, answers: { q1: answer }, submit: false });
        await saveFormResponse({ ...args, formId, answers: { q1: answer }, submit: true });
        const saved = (await getDoc(doc(firestore, `forms/${formId}/versions/1/responses/s1`))).data();
        if (saved.status !== 'submitted' || saved.answers.q1 !== answer) {
          throw new Error(`Response for ${formId} was not stored.`);
        }
      }
        for (const [kind, formId, answer] of [
          ['assessment', 'a_live', 'Another draft'], ['evaluation', 'e_live', 3],
        ]) {
          await setDoc(doc(firestore, 'students/s3'), { status: 'verified', yearLevel: 1, college: 'Education' });
          const draftArgs = { ...args, user: { uid: 's3', role: 'student' }, formId,
            answers: { q1: answer }, submit: false };
          await saveFormResponse(draftArgs);
          const before = (await getDoc(doc(firestore, `forms/${formId}/versions/1/responses/s3`))).data();
          await assert.rejects(saveFormResponse({ ...draftArgs, now: () => 200 }));
          await assert.rejects(saveFormResponse({ ...draftArgs, submit: true, now: () => 201 }));
          await assert.rejects(updateFormDeadline({ db, kind, draftId: 'live', expectedVersion: 2,
            deadlineAt: 400, now: () => 250, serverTimestamp }));
          await updateFormDeadline({ db, kind, draftId: 'live', expectedVersion: 1,
            deadlineAt: 400, now: () => 250, serverTimestamp });
          const privateVersion = (await getDoc(doc(firestore, `forms/${formId}/versions/1`))).data();
          const publicVersion = (await getDoc(doc(firestore, `publishedForms/${formId}`))).data();
          const after = (await getDoc(doc(firestore, `forms/${formId}/versions/1/responses/s3`))).data();
          const submitted = (await getDoc(doc(firestore, `forms/${formId}/versions/1/responses/s1`))).data();
          assert.equal(privateVersion.deadlineAt, 400);
          assert.equal(publicVersion.deadlineAt, 400);
          assert.deepEqual(after, before);
          assert.equal(submitted.status, 'submitted');
          await saveFormResponse({ ...draftArgs, submit: true, now: () => 250 });
          await assert.rejects(saveFormResponse({ ...draftArgs, submit: true, now: () => 250 }));
        }
      const results = await Promise.allSettled([
        saveFormResponse(args), saveFormResponse(args),
      ]);
      if (results.filter((result) => result.status === 'fulfilled').length !== 1) {
        throw new Error('Exactly one concurrent submission must succeed.');
      }
      if ((await getDoc(doc(firestore, 'forms/f1/versions/1/responses/s1'))).data().status !== 'submitted') {
        throw new Error('Submitted response was not stored.');
      }
      const rejected = await Promise.allSettled([
        saveFormResponse({ ...args, user: { uid: 's2', role: 'student' } }),
      ]);
      if (rejected[0].status !== 'rejected') throw new Error('Ineligible student was not rejected.');

      await setDoc(doc(firestore, 'forms/f2'), {
        kind: 'assessment', version: 0, published: false,
        draft: {
          title: 'Assessment', description: '', instructions: '',
          scoringEnabled: true, eligibleYears: [1], startAt: 100, deadlineAt: 200,
          questions: [{
            id: 'q1', prompt: 'Question', type: 'multipleChoice', required: true, points: 2,
            choices: [
              { id: 'a', label: 'A', isCorrect: true },
              { id: 'b', label: 'B', isCorrect: false },
            ],
          }],
        },
      });
      await publishForm({ db, formId: 'f2', now: () => 150, serverTimestamp });
      const publicDoc = (await getDoc(doc(firestore, 'publishedForms/f2'))).data();
      if (JSON.stringify(publicDoc).includes('isCorrect')) {
        throw new Error('Published questionnaire leaked an answer key.');
      }
      const handler = createFormResponseHandler({
        db, serverTimestamp, now: () => 150,
        auth: { verifyIdToken: async (token, revoked) => {
          if (!revoked || token !== 'student-token') throw new Error('Unexpected token');
          return { uid: 's1', role: 'student' };
        } },
      });
      const res = {
        setHeader() {},
        status(code) { this.code = code; return this; },
        json(body) { this.body = body; return this; },
        end() { return this; },
      };
      await handler({
        method: 'POST', headers: { authorization: 'Bearer student-token' },
        body: { formId: 'f2', versionNumber: 1, answers: { q1: ['a'] }, submit: true },
      }, res);
      if (res.code !== 200 || res.body.score !== 2) throw new Error('API submission failed.');
      const stored = (await getDoc(doc(firestore, 'forms/f2/versions/1/responses/s1'))).data();
      if (stored.status !== 'submitted' || stored.score !== 2) {
        throw new Error('API did not persist the verified student response.');
      }
      await setDoc(doc(firestore, 'teacherAssignments/t1'), {
        teacherName: 'Instructor', teacherCode: 'T01', subjectName: 'Subject',
        subjectCode: 'S01', collegeDepartment: 'College', program: 'Program',
        assignedYearLevel: 1, archived: false,
      });
      await setDoc(doc(firestore, 'forms/e1'), {
        kind: 'evaluation', version: 0, published: false,
        draft: {
          title: 'Evaluation', description: '', instructions: '', teacherId: 't1',
          scoringEnabled: false, eligibleYears: [1], startAt: 100, deadlineAt: 200,
          questions: [{ id: 'q1', prompt: 'Question', type: 'shortAnswer', required: true }],
        },
      });
      await publishForm({ db, formId: 'e1', now: () => 150, serverTimestamp });
      await updateDoc(doc(firestore, 'teacherAssignments/t1'), { teacherName: 'Changed' });
      const evaluation = (await getDoc(doc(firestore, 'publishedForms/e1'))).data();
      if (evaluation.teacher.teacherName !== 'Instructor' || evaluation.teacher.subjectCode !== 'S01') {
        throw new Error('The published teacher assignment was not preserved.');
      }
      await assert.rejects(saveFormResponse({ ...args, formId: 'e1',
        answers: { q1: 'answer' }, submit: false }), /department/);
      await assert.rejects(saveFormResponse({ ...args, formId: 'e1',
        answers: { q1: 'answer' }, submit: true }), /department/);
    });

    const student = env.authenticatedContext('s1', { role: 'student' }).firestore();
    const otherStudent = env.authenticatedContext('s2', { role: 'student' }).firestore();
    const otherDepartment = env.authenticatedContext('s4', { role: 'student' }).firestore();
    const pending = env.authenticatedContext('pending', { role: 'student' }).firestore();
    const guidance = env.authenticatedContext('g1', {
      role: 'guidance', email: 'g1@gmail.com',
    }).firestore();
    const anonymous = env.unauthenticatedContext().firestore();
    await env.withSecurityRulesDisabled(async (context) => {
      await setDoc(doc(context.firestore(), 'students/pending'), { status: 'pending', yearLevel: 1 });
      await setDoc(doc(context.firestore(), 'staff/g1@gmail.com'), {
        uid: 'g1', active: true, role: 'guidance_personnel',
      });
    });
    await assertFails(getDoc(doc(student, 'forms/f1/versions/1')));
    await assertSucceeds(getDoc(doc(student, 'publishedForms/f2')));
    await assertSucceeds(getDoc(doc(student, 'publishedForms/a_live')));
    await assertSucceeds(getDoc(doc(student, 'publishedForms/e_live')));
    await assertFails(getDoc(doc(otherStudent, 'publishedForms/a_live')));
    await assertFails(getDoc(doc(otherStudent, 'publishedForms/e_live')));
    await assertFails(getDoc(doc(otherDepartment, 'publishedForms/e_live')));
    await assertFails(getDoc(doc(student, 'publishedForms/e1')));
    await assertSucceeds(getDoc(doc(student, 'forms/e_live/versions/1/responses/s1')));
    await assertFails(getDoc(doc(otherDepartment, 'forms/e_live/versions/1/responses/s4')));
    await assertSucceeds(getDoc(doc(guidance, 'forms/a_live/versions/1/responses/s1')));
    await assertSucceeds(getDoc(doc(guidance, 'forms/e_live/versions/1/responses/s1')));
    await assertFails(getDoc(doc(otherStudent, 'publishedForms/f2')));
    await assertFails(getDoc(doc(pending, 'publishedForms/f2')));
    await assertFails(getDoc(doc(anonymous, 'publishedForms/f2')));
    await assertSucceeds(getDocs(query(
      collection(student, 'publishedForms'),
      where('published', '==', true), where('kind', '==', 'assessment'), where('eligibleYears', 'array-contains', 1),
    )));
    await assertSucceeds(getDocs(query(
      collection(student, 'publishedForms'),
      where('published', '==', true), where('kind', '==', 'evaluation'),
      where('assignedDepartment', '==', 'Education'), where('eligibleYears', 'array-contains', 1),
    )));
    await assertFails(getDocs(query(
      collection(student, 'publishedForms'),
      where('published', '==', true), where('kind', '==', 'evaluation'),
      where('assignedDepartment', '==', 'Sciences'), where('eligibleYears', 'array-contains', 1),
    )));
    await assertFails(getDocs(query(
      collection(student, 'publishedForms'),
      where('published', '==', true), where('kind', '==', 'evaluation'), where('eligibleYears', 'array-contains', 1),
    )));
    await assertFails(getDocs(query(
      collection(student, 'publishedForms'),
      where('published', '==', true), where('eligibleYears', 'array-contains', 2),
    )));
    await assertFails(getDocs(collection(student, 'publishedForms')));
    await assertFails(updateDoc(doc(guidance, 'publishedForms/f2'), { questions: [] }));
    await assertSucceeds(getDoc(doc(student, 'forms/f2/versions/1/responses/s1')));
    await assertFails(getDoc(doc(otherStudent, 'forms/f2/versions/1/responses/s1')));
    await assertFails(getDoc(doc(pending, 'forms/f2/versions/1/responses/pending')));
    await assertSucceeds(getDoc(doc(guidance, 'forms/f2/versions/1/responses/s1')));
    await assertFails(setDoc(doc(student, 'forms/f1/versions/1/responses/s1'), { status: 'submitted' }));
    await assertFails(updateDoc(doc(guidance, 'forms/f2/versions/1'), { questions: [] }));
    await assertFails(deleteDoc(doc(student, 'forms/f2/versions/1/responses/s1')));
    await assertSucceeds(getDoc(doc(guidance, 'forms/f1')));
    await env.withSecurityRulesDisabled(async (context) => {
      const firestore = context.firestore();
      const ref = (path) => ({
        path, collection: (name) => ({ doc: (id) => ref(`${path}/${name}/${id}`) }),
      });
      const db = {
        collection: (name) => ({ doc: (id) => ref(`${name}/${id}`) }),
        runTransaction: (callback) => runTransaction(firestore, (transaction) => callback({
          get: async (target) => {
            const snap = await transaction.get(doc(firestore, target.path));
            return { exists: snap.exists(), data: () => snap.data() };
          },
          update: (target, value) => transaction.update(doc(firestore, target.path), value),
        })),
      };
      for (const kind of ['assessment', 'evaluation']) {
        await changeFormState({ db, kind, draftId: 'live', expectedVersion: 1,
          action: kind === 'assessment' ? 'archive' : 'delete', serverTimestamp });
        const formId = `${kind === 'assessment' ? 'a' : 'e'}_live`;
        const stored = await getDoc(doc(firestore, `forms/${formId}/versions/1/responses/s1`));
        if (stored.data().status !== 'submitted') throw new Error('Stored response was lost.');
        await assertFails(getDoc(doc(student, `publishedForms/${formId}`)));
        await assertSucceeds(getDoc(doc(guidance, `forms/${formId}/versions/1/responses/s1`)));
        await assert.rejects(saveFormResponse({ db, user: { uid: 's1', role: 'student' },
          formId, versionNumber: 1, answers: {}, submit: false, now: () => 150, serverTimestamp }));
        await changeFormState({ db, kind, draftId: 'live', expectedVersion: 1,
          action: 'draft', serverTimestamp });
        const draft = await getDoc(doc(firestore, `${kind === 'assessment' ? 'assessmentDrafts' : 'evaluationDrafts'}/live`));
        if (draft.data().archived || draft.data().deleted) throw new Error('Recovery failed.');
      }
    });
    console.log('Publication, submissions, isolation and access rules passed.');
  } finally {
    await env.cleanup();
  }
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
