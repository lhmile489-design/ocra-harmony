import abilityTest from './Ability.test';
import cryptoDeviceTest from './CryptoDevice.test';
import storageDeviceTest from './StorageDevice.test';
import transportDeviceTest from './TransportDevice.test';

export default function testsuite() {
  abilityTest();
  cryptoDeviceTest();
  storageDeviceTest();
  transportDeviceTest();
}
