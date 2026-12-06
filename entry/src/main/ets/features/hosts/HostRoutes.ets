export class HostEditParam {
  hostId: string = '';

  constructor(hostId: string) {
    this.hostId = hostId;
  }
}

export class ProtocolBlockParam {
  hostId: string = '';
  blockKind: string = '';

  constructor(hostId: string, blockKind: string) {
    this.hostId = hostId;
    this.blockKind = blockKind;
  }
}
