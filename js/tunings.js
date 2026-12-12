// Afinaciones en números MIDI, de cuerda más grave a más aguda
export const TUNINGS = [
  { id: 'gtr-std', group: 'Guitarra', name: 'Estándar (Mi La Re Sol Si Mi)', notes: [40, 45, 50, 55, 59, 64] },
  { id: 'gtr-dropd', group: 'Guitarra', name: 'Drop D', notes: [38, 45, 50, 55, 59, 64] },
  { id: 'gtr-eb', group: 'Guitarra', name: 'Medio tono abajo (Mi♭)', notes: [39, 44, 49, 54, 58, 63] },
  { id: 'gtr-d', group: 'Guitarra', name: 'Un tono abajo (Re)', notes: [38, 43, 48, 53, 57, 62] },
  { id: 'gtr-dropc', group: 'Guitarra', name: 'Drop C', notes: [36, 43, 48, 53, 57, 62] },
  { id: 'gtr-openg', group: 'Guitarra', name: 'Open G', notes: [38, 43, 50, 55, 59, 62] },
  { id: 'gtr-opend', group: 'Guitarra', name: 'Open D', notes: [38, 45, 50, 54, 57, 62] },
  { id: 'gtr-dadgad', group: 'Guitarra', name: 'DADGAD', notes: [38, 45, 50, 55, 57, 62] },
  { id: 'gtr-7', group: 'Guitarra', name: '7 cuerdas (Si grave)', notes: [35, 40, 45, 50, 55, 59, 64] },
  { id: 'bass-4', group: 'Bajo', name: '4 cuerdas (Mi La Re Sol)', notes: [28, 33, 38, 43] },
  { id: 'bass-4-dropd', group: 'Bajo', name: '4 cuerdas Drop D', notes: [26, 33, 38, 43] },
  { id: 'bass-4-eb', group: 'Bajo', name: '4 cuerdas medio tono abajo', notes: [27, 32, 37, 42] },
  { id: 'bass-5', group: 'Bajo', name: '5 cuerdas (Si Mi La Re Sol)', notes: [23, 28, 33, 38, 43] },
  { id: 'bass-6', group: 'Bajo', name: '6 cuerdas (Si … Do)', notes: [23, 28, 33, 38, 43, 48] },
  { id: 'uke', group: 'Otros', name: 'Ukelele (Sol Do Mi La)', notes: [67, 60, 64, 69] },
];
