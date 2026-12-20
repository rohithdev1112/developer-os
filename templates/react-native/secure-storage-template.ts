import * as SecureStore from 'expo-secure-store';

/**
 * Typed Keychain (iOS) / Keystore (Android) encrypted storage wrapper.
 * SECURITY:
 * - Store tokens, session identifiers, and encryption keys ONLY here.
 * - NEVER store credentials or PII in unencrypted `AsyncStorage`.
 * - Values must remain under 2048 bytes (iOS Keychain / Android compatibility limit).
 */
const STORAGE_KEYS = {
  accessToken: 'auth.access_token',
  refreshToken: 'auth.refresh_token',
  deviceId: 'device.install_id',
} as const;

type StorageKey = (typeof STORAGE_KEYS)[keyof typeof STORAGE_KEYS];

const SECURE_OPTIONS: SecureStore.SecureStoreOptions = {
  keychainAccessible: SecureStore.AFTER_FIRST_UNLOCK_THIS_DEVICE_ONLY,
};

async function readSecret(key: StorageKey): Promise<string | null> {
  try {
    return await SecureStore.getItemAsync(key, SECURE_OPTIONS);
  } catch {
    return null;
  }
}

async function writeSecret(key: StorageKey, value: string): Promise<void> {
  if (value.length === 0) {
    throw new Error(`Refusing to store empty value for secure key "${key}".`);
  }
  await SecureStore.setItemAsync(key, value, SECURE_OPTIONS);
}

async function deleteSecret(key: StorageKey): Promise<void> {
  try {
    await SecureStore.deleteItemAsync(key, SECURE_OPTIONS);
  } catch {
    // Safe idempotent delete when key does not exist on platform store.
  }
}

export const secureStorage = {
  getAccessToken(): Promise<string | null> {
    return readSecret(STORAGE_KEYS.accessToken);
  },

  setAccessToken(token: string): Promise<void> {
    return writeSecret(STORAGE_KEYS.accessToken, token);
  },

  getRefreshToken(): Promise<string | null> {
    return readSecret(STORAGE_KEYS.refreshToken);
  },

  setRefreshToken(token: string): Promise<void> {
    return writeSecret(STORAGE_KEYS.refreshToken, token);
  },

  getDeviceId(): Promise<string | null> {
    return readSecret(STORAGE_KEYS.deviceId);
  },

  setDeviceId(id: string): Promise<void> {
    return writeSecret(STORAGE_KEYS.deviceId, id);
  },

  async clearSession(): Promise<void> {
    await Promise.all([
      deleteSecret(STORAGE_KEYS.accessToken),
      deleteSecret(STORAGE_KEYS.refreshToken),
    ]);
  },
} as const;
