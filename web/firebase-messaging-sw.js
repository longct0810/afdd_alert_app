importScripts(
  'https://www.gstatic.com/firebasejs/10.14.1/firebase-app-compat.js',
);
importScripts(
  'https://www.gstatic.com/firebasejs/10.14.1/firebase-messaging-compat.js',
);

firebase.initializeApp({
  apiKey: 'AIzaSyDsUEfhuLyo3uwzB8ZTORNH8MQFrtI_5pE',
  authDomain: 'amiss-mobile.firebaseapp.com',
  projectId: 'amiss-mobile',
  storageBucket: 'amiss-mobile.firebasestorage.app',
  messagingSenderId: '1062351058651',
  appId: '1:1062351058651:web:11cd9a03f036d8a72d7efe',
  measurementId: 'G-4GCGVCDJQ0',
});

firebase.messaging().onBackgroundMessage((message) => {
  const notification = message.notification || {};
  self.registration.showNotification(notification.title || 'Amiss Mobile', {
    body: notification.body || '',
    icon: '/icons/Icon-192.png',
    data: message.data || {},
  });
});
