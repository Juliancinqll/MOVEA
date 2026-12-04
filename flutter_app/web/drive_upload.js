// Subida de videos a Google Drive desde el navegador del administrador.
// Usa Google Identity Services (token OAuth con permiso `drive.file`: solo ve los
// archivos que esta misma app crea) y la subida reanudable de la API de Drive.
(function () {
  const SCOPE = 'https://www.googleapis.com/auth/drive.file';
  const FOLDER_NAME = 'Movea';
  let tokenClient = null;
  let accessToken = null;
  let expiresAt = 0;
  let folderId = null;
  let chosenFolder = null; // carpeta elegida con el selector de Google (persistente)
  try { chosenFolder = JSON.parse(localStorage.getItem('moveaDriveFolder') || 'null'); } catch (_) {}
  let pickerLoaded = null;

  function loadPicker() {
    if (pickerLoaded) return pickerLoaded;
    pickerLoaded = new Promise((resolve, reject) => {
      const done = () => window.gapi.load('picker', { callback: resolve, onerror: () => reject(fail('No se pudo cargar el selector de Google.')) });
      if (window.gapi) return done();
      const sc = document.createElement('script');
      sc.src = 'https://apis.google.com/js/api.js';
      sc.onload = done;
      sc.onerror = () => reject(fail('No se pudo cargar el selector de Google.'));
      document.head.appendChild(sc);
    }).catch((e) => { pickerLoaded = null; throw e; });
    return pickerLoaded;
  }

  function fail(message) {
    const e = new Error(message);
    e.userMessage = message;
    return e;
  }

  async function api(path, options) {
    const res = await fetch('https://www.googleapis.com' + path, {
      ...options,
      headers: { Authorization: 'Bearer ' + accessToken, 'Content-Type': 'application/json', ...(options && options.headers) },
    });
    if (res.status === 401) { accessToken = null; throw fail('La sesión de Google venció. Conecta Drive de nuevo.'); }
    if (!res.ok) throw fail('Google Drive respondió con error ' + res.status + '.');
    return res.json();
  }

  async function ensureFolder() {
    if (chosenFolder) return chosenFolder.id;
    if (folderId) return folderId;
    const q = encodeURIComponent("name='" + FOLDER_NAME + "' and mimeType='application/vnd.google-apps.folder' and trashed=false");
    const found = await api('/drive/v3/files?q=' + q + '&fields=files(id)&pageSize=1');
    if (found.files && found.files.length) return (folderId = found.files[0].id);
    const created = await api('/drive/v3/files?fields=id', {
      method: 'POST',
      body: JSON.stringify({ name: FOLDER_NAME, mimeType: 'application/vnd.google-apps.folder' }),
    });
    return (folderId = created.id);
  }

  function pickFile(accept) {
    return new Promise((resolve) => {
      const input = document.createElement('input');
      input.type = 'file';
      input.accept = accept;
      input.onchange = () => resolve(input.files && input.files[0] ? input.files[0] : null);
      input.addEventListener('cancel', () => resolve(null));
      input.click();
    });
  }

  function putFile(uploadUrl, file, onProgress) {
    return new Promise((resolve, reject) => {
      const xhr = new XMLHttpRequest();
      xhr.open('PUT', uploadUrl);
      xhr.upload.onprogress = (e) => { if (e.lengthComputable) onProgress(e.loaded / e.total); };
      xhr.onerror = () => reject(fail('Se cortó la conexión durante la subida.'));
      xhr.onload = () => {
        if (xhr.status >= 200 && xhr.status < 300) {
          try { resolve(JSON.parse(xhr.responseText).id); } catch (_) { reject(fail('Respuesta inesperada de Drive.')); }
        } else if (xhr.status === 401) {
          accessToken = null;
          reject(fail('La sesión de Google venció. Conecta Drive de nuevo.'));
        } else {
          reject(fail('Drive rechazó el archivo (error ' + xhr.status + ').'));
        }
      };
      xhr.send(file);
    });
  }

  window.moveaDrive = {
    isReady() { return !!(window.google && google.accounts && google.accounts.oauth2); },
    isConnected() { return !!accessToken && Date.now() < expiresAt - 60000; },

    // Debe llamarse desde un clic del usuario (abre la ventana de Google).
    connect(clientId) {
      return new Promise((resolve, reject) => {
        if (!this.isReady()) return reject(fail('No se pudo cargar Google. Revisa tu conexión.'));
        tokenClient = google.accounts.oauth2.initTokenClient({
          client_id: clientId,
          scope: SCOPE,
          callback: (r) => {
            if (r.error || !r.access_token) return reject(fail('No se autorizó el acceso a Google Drive.'));
            accessToken = r.access_token;
            expiresAt = Date.now() + (Number(r.expires_in) || 3600) * 1000;
            folderId = null;
            resolve(true);
          },
          error_callback: () => reject(fail('Se cerró la ventana de Google sin autorizar.')),
        });
        tokenClient.requestAccessToken();
      });
    },

    folderName() { return chosenFolder ? chosenFolder.name : null; },
    clearFolder() { chosenFolder = null; localStorage.removeItem('moveaDriveFolder'); },

    // Abre el selector de Google para elegir una carpeta existente del Drive.
    // Elegirla le da a la app permiso (drive.file) sobre esa carpeta.
    async pickFolder(apiKey) {
      if (!this.isConnected()) throw fail('Conecta Google Drive primero.');
      await loadPicker();
      return new Promise((resolve) => {
        const view = new google.picker.DocsView(google.picker.ViewId.FOLDERS)
          .setSelectFolderEnabled(true)
          .setIncludeFolders(true)
          .setMimeTypes('application/vnd.google-apps.folder');
        new google.picker.PickerBuilder()
          .addView(view)
          .setOAuthToken(accessToken)
          .setDeveloperKey(apiKey)
          .setTitle('Elige la carpeta de destino')
          .setLocale('es')
          .setCallback((d) => {
            if (d.action === google.picker.Action.PICKED && d.docs && d.docs[0]) {
              chosenFolder = { id: d.docs[0].id, name: d.docs[0].name };
              localStorage.setItem('moveaDriveFolder', JSON.stringify(chosenFolder));
              resolve(chosenFolder.name);
            } else if (d.action === google.picker.Action.CANCEL) {
              resolve(null);
            }
          })
          .build()
          .setVisible(true);
      });
    },

    // Debe llamarse desde un clic del usuario (abre el selector de archivos).
    // Devuelve el id del archivo en Drive, o null si se canceló la selección.
    async pickAndUpload(accept, onProgress) {
      if (!this.isConnected()) throw fail('Conecta Google Drive primero.');
      const file = await pickFile(accept);
      if (!file) return null;
      onProgress(0);
      const parent = await ensureFolder();
      const init = await fetch(
        'https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&fields=id',
        {
          method: 'POST',
          headers: {
            Authorization: 'Bearer ' + accessToken,
            'Content-Type': 'application/json; charset=UTF-8',
            'X-Upload-Content-Type': file.type || 'video/mp4',
            'X-Upload-Content-Length': String(file.size),
          },
          body: JSON.stringify({ name: file.name, parents: [parent] }),
        },
      );
      if (init.status === 401) { accessToken = null; throw fail('La sesión de Google venció. Conecta Drive de nuevo.'); }
      const uploadUrl = init.headers.get('Location');
      if (!init.ok || !uploadUrl) throw fail('Drive no aceptó iniciar la subida (error ' + init.status + ').');
      const id = await putFile(uploadUrl, file, onProgress);
      await api('/drive/v3/files/' + id + '/permissions', {
        method: 'POST',
        body: JSON.stringify({ role: 'reader', type: 'anyone' }),
      });
      onProgress(1);
      return id;
    },
  };
})();
