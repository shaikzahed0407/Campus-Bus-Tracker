import { initializeApp } from 'firebase/app';
import { getAuth } from 'firebase/auth';
import { getFirestore } from 'firebase/firestore';

const firebaseConfig = {
  apiKey: 'AIzaSyAQYRomf5T1QKC4PF5sV2VsKAHP-DU_nsc',
  authDomain: 'student-bus-tracker-14e79.firebaseapp.com',
  projectId: 'student-bus-tracker-14e79',
  storageBucket: 'student-bus-tracker-14e79.firebasestorage.app',
  messagingSenderId: '815206074944',
  appId: '1:815206074944:web:9ee0ffe28d0c6b79acada5',
  measurementId: 'G-RYNXH4NTW5',
};

export const app = initializeApp(firebaseConfig);
export const auth = getAuth(app);
export const db = getFirestore(app);
