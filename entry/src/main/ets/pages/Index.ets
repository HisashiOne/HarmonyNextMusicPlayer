import { BusinessError } from '@kit.BasicServicesKit';
import { media } from '@kit.MediaKit';
import { abilityAccessCtrl, common, Permissions, WantAgent, wantAgent } from '@kit.AbilityKit';
import { avSession } from '@kit.AVSessionKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { PromptAction } from '@kit.ArkUI';


const permissions: Array<Permissions> = ['ohos.permission.INTERNET'];

function reqPermissionsFromUser(permissions: Array<Permissions>, context: common.UIAbilityContext): void {
  let atManager: abilityAccessCtrl.AtManager = abilityAccessCtrl.createAtManager();
  // The return value of requestPermissionsFromUser determines whether to display a dialog box to request user authorization.
  atManager.requestPermissionsFromUser(context, permissions).then((data) => {
    let grantStatus: Array<number> = data.authResults;
    let length: number = grantStatus.length;
    for (let i = 0; i < length; i++) {
      if (grantStatus[i] === 0) {
        // If the user grants the permission, your app can continue the operation.
      } else {
        // If the user denies the permission, display a message indicating that user authorization is required, and guide the user to set the permission in Settings.
        return;
      }
    }
    // Authorization is successful.
  }).catch((err: BusinessError) => {
    console.error(`Oops! connection failure,Try again. ${err.code}`);
  })
}

function callback(info: backgroundTaskManager.ContinuousTaskCancelInfo) {
  console.info('OnContinuousTaskCancel callback id ' + info.id);
  console.info('OnContinuousTaskCancel callback reason ' + info.reason);
}

@Entry
@Component
struct Index {
  @State receivedId: number = 0;
  @State isLoading: boolean = false;
  public audioTrackList: number[] = [];
  public videoTrackList: number[] = [];
  private playIcon: Resource = $r('app.media.play_icon'); // Resource for play icon
  private pauseIcon: Resource = $r('app.media.pause');
  private avPlayer: media.AVPlayer | null = null;
  @State isPlaying: boolean = false;
  private session: avSession.AVSession | null = null;

  uiContext: UIContext = this.getUIContext();
  promptAction: PromptAction = this.uiContext.getPromptAction();

  async createSession() {
    let type: avSession.AVSessionType = 'audio';
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;

    this.session = await avSession.createAVSession(context, 'SESSION_NAME', type);
    let metadata: avSession.AVMetadata = {
      assetId: '0',
      title: 'TITLE',
      mediaImage: 'IMAGE',
      artist: 'ARTIST',
    };
    this.session.setAVMetadata(metadata).then(() => {
      console.info(`SetAVMetadata successfully`);
    }).catch((err: BusinessError) => {
      console.error(`Failed to set AVMetadata. Code: ${err.code}, message: ${err.message}`);
    });
    let playbackState: avSession.AVPlaybackState = {
      state:avSession.PlaybackState.PLAYBACK_STATE_PAUSE,
      isFavorite:false
    };
    this.session.setAVPlaybackState(playbackState, (err) => {
      if (err) {
        console.error(`Failed to set AVPlaybackState. Code: ${err.code}, message: ${err.message}`);
      } else {
        console.info(`SetAVPlaybackState successfully`);
      }
    });

    this.setListenerForMesFromController(this.session)
    await this.session.activate();
    console.info(`session create done : sessionId : ${this.session.sessionId}`);
  }

  async setListenerForMesFromController(session: avSession.AVSession) {
    let playbackState: avSession.AVPlaybackState = {
      state:avSession.PlaybackState.PLAYBACK_STATE_PAUSE,
      isFavorite:false
    };
    session.on('play', async () => {
      console.info(`on play , do play task`);
      this.avPlayer?.play();
      this.isPlaying = true;
      playbackState = {
        state: avSession.PlaybackState.PLAYBACK_STATE_PLAY,
      };
      await session.setAVPlaybackState(playbackState);
    });
    session.on('pause', async () => {
      console.info(`on pause , do pause task`);
      this.avPlayer?.pause();
      this.isPlaying = false;
      playbackState = {
        state: avSession.PlaybackState.PLAYBACK_STATE_PAUSE,
      };
      await session.setAVPlaybackState(playbackState);
    });
    session.on('stop', async () => {
      console.info(`on stop , do stop task`);
      this.avPlayer?.stop();
      this.isPlaying = false;
      playbackState = {
        state: avSession.PlaybackState.PLAYBACK_STATE_PAUSE,
      };
      await session.setAVPlaybackState(playbackState);
    });
    /*session.on('playNext', () => {
      console.info(`on playNext , do playNext task`);
    });
    session.on('playPrevious', () => {
      console.info(`on playPrevious , do playPrevious task`);
    });
    session.on('fastForward', () => {
      console.info(`on fastForward , do fastForward task`);
    });
    session.on('rewind', () => {
      console.info(`on rewind , do rewind task`);
    });

    session.on('seek', (time) => {
      console.info(`on seek , the seek time is ${time}`);
    });
    session.on('setSpeed', (speed) => {
      console.info(`on setSpeed , the speed is ${speed}`);
      // do some tasks ···
    });
    session.on('setLoopMode', (mode) => {
      console.info(`on setLoopMode , the loop mode is ${mode}`);
    });
    session.on('toggleFavorite', (assetId) => {
      console.info(`on toggleFavorite , the target asset Id is ${assetId}`);
    });*/
  }

  aboutToAppear() {
    console.error(`aboutToAppear`);
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    reqPermissionsFromUser(permissions, context);
    this.startContinuousTask();
    this.initializePlayer();
    this.createSession();
  }

  aboutToDisappear(): void {
    console.error(`aboutToDisappear`);
    this.stopContinuousTask();
    this.releasePlayer();
    this.releaseSession();

  }

  /**
   * Deregister a session callback.
   */
  async releaseSession(): Promise<void> {
    if (this.session) {
      this.session.off('play');
      this.session.off('pause');
      this.session.off('stop');

      // Destroys a created session.
      this.session.destroy((err) => {
        if (err) {
          console.error(`AVSession destroy error, code: ${err.code}, message: ${err.message}`);
        } else {
          console.info('AVSession destroy.');
        }
      });
    }
  }

  onPageHide() {
    // The application page is returned to the background, and a long-time task keep-alive playback is applied for.
    console.error(`onPageHide`);
    //this.startContinuousTask();
  }

  async initializePlayer() {
    try {
      // Create an AVPlayer instance.
      this.avPlayer = await media.createAVPlayer();
      this.setAVPlayerCallback(this.avPlayer);
      this.avPlayer.url = 'http://s1-webradio.rockantenne.de/70er-rock/stream/mp3';//work
    } catch (error) {
      console.error(`Failed to initialize AVPlayer: ${error}`);
      this.avPlayer = null;
    }
  }

  async setVolume(): Promise<void> {
    if (this.avPlayer) {
      try {
        await this.avPlayer.setVolume(1);
      } catch (error) {
        console.error(`Failed to set AVPlayer volume: ${error}`);
      }
    } else {
      console.error('AVPlayer is not initialized, cannot set volume.');
    }
  }

  OnContinuousTaskCancel() {
    try {
      backgroundTaskManager.on("continuousTaskCancel", callback);
      console.info(`Succeeded in operationing OnContinuousTaskCancel.`);
    } catch (error) {
      console.error(`Operation OnContinuousTaskCancel failed. code is ${(error as BusinessError).code} message is ${(error as BusinessError).message}`);
    }
  }

  stopContinuousTask() {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    backgroundTaskManager.stopBackgroundRunning(context).then(() => {
      console.info(`Succeeded in operationing stopBackgroundRunning.`);
    }).catch((err: BusinessError) => {
      console.error(`Failed to operation stopBackgroundRunning. Code is ${err.code}, message is ${err.message}`);
    });
  }

  startContinuousTask() {
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    let wantAgentInfo: wantAgent.WantAgentInfo = {
      wants: [
        {
          bundleName: "com.virtual.zaiga.demo.dtsetraining01",
          abilityName: "EntryAbility"
        }
      ],
      actionType: wantAgent.OperationType.START_ABILITY,
      requestCode: 0,
      actionFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG],
    };

    try {
      wantAgent.getWantAgent(wantAgentInfo).then((wantAgentObj: WantAgent) => {
        try {
          let list: Array<string> = ["audioPlayback"];
          backgroundTaskManager.startBackgroundRunning(context,
            list, wantAgentObj).then(() => {
            console.info(`Succeeded in operationing startBackgroundRunning.`);
          }).catch((err: BusinessError) => {
            console.error(`Failed to operation startBackgroundRunning. Code is ${err.code}, messag        e is ${err.message}`);
          });
        } catch (error) {
          console.error(`Failed to Operation startBackgroundRunning. code is ${(error as BusinessError).code} message is ${(error as BusinessError).message}`);
        }
      });
    } catch (error) {
      console.error(`Failed to Operation getWantAgent. code is ${(error as BusinessError).code} message is ${(error as BusinessError).message}`);
    }
  }

  setAVPlayerCallback(avPlayer: media.AVPlayer) {
    avPlayer.on('availableBitrates', (bitrates: Array<number>) => {
      console.info('availableBitrates called, and availableBitrates length is: ' + bitrates.length);
    })
    avPlayer.on('bitrateDone', (bitrate: number) => {
      console.info('bitrateDone called, and bitrate value is: ' + bitrate);
    })
    avPlayer.on('seekDone', (seekDoneTime: number) => {
      console.info(`AVPlayer seek succeeded, seek time is ${seekDoneTime}`);
    })

    avPlayer.on('error', (err: BusinessError) => {
      console.error(`Invoke avPlayer failed, code is ${err.code}, message is ${err.message}`);
      this.promptAction.openToast({
        message: 'Please check network',
        duration: 5000,
      }).then((toastId: number) => {

      })
        .catch((error: BusinessError) => {
          console.error(`openToast error code is ${error.code}, message is ${error.message}`);
        })
      avPlayer.reset();
    })
    avPlayer.on('stateChange', async (state: string, reason: media.StateChangeReason) => {
      console.info('AVPlayer state === ' + state);
      switch (state) {
        case 'idle':
          avPlayer.release();
          this.avPlayer = null;
          this.isPlaying = false;
          break;
        case 'initialized':
          console.info('AVPlayer state initialized called.');
          /*avPlayer.audioRendererInfo = {
            usage: audio.StreamUsage.STREAM_USAGE_MUSIC,
            rendererFlags: 0
          };*/
          avPlayer.prepare();
          break;
        case 'prepared':
          console.info('AVPlayer state prepared called.');
          if (!this.isPlaying) {
            try {
              await this.avPlayer!.play();
              let playbackState:avSession.AVPlaybackState= {
                state: avSession.PlaybackState.PLAYBACK_STATE_PLAY,
              };
              await this.session?.setAVPlaybackState(playbackState);
              this.setVolume();
            } catch (error) {
              console.error(`Failed to resume AVPlayer: ${error}`);
            }
          }
          break;
        case 'playing':
          console.info('AVPlayer state playing called.');
          this.isPlaying = true;
          break;
        case 'paused':
          console.info('AVPlayer state paused called.');
          this.isPlaying = false;
          break;
        case 'completed':
          console.error('AVPlayer state completed called.');
          avPlayer.stop();
          this.isPlaying = false;
          break;
        case 'stopped':
          console.error('AVPlayer state stopped called.');
          avPlayer.reset();
          this.isPlaying = false;
          let playbackState:avSession.AVPlaybackState= {
            state: avSession.PlaybackState.PLAYBACK_STATE_PAUSE,
          };
          await this.session?.setAVPlaybackState(playbackState);
          break;
        case 'released':
          console.error('AVPlayer state released called.');
          break;
        default:
          console.error('AVPlayer state unknown called.');
          break;
      }
    })
    avPlayer.on('bufferingUpdate', (infoType: media.BufferingInfoType, value: number) => {
      console.info(`AVPlayer bufferingUpdate, infoType is ${infoType}, value is ${value}.`);
    })
  }

  async audioPlayerPlay() {
    console.error("AV Player Play ");
    if(this.avPlayer){
      this.resumePlayer();
    } else {
      this.initializePlayer()
    }

  }

  async audioPlayerPause() {
    console.error("AV Player pause ");
    this.pausePlayer();
  }

  async pausePlayer() {
    if (this.avPlayer && this.isPlaying) {
      try {
        await this.avPlayer.pause();
        let playbackState:avSession.AVPlaybackState= {
          state: avSession.PlaybackState.PLAYBACK_STATE_PAUSE,
        };
        await this.session?.setAVPlaybackState(playbackState);

      } catch (error) {
        console.error(`Failed to pause AVPlayer: ${error}`);
      }
    } else if (!this.avPlayer) {
      console.warn('AVPlayer is not initialized.');
    } else {
      console.warn('Player is not currently playing.');
    }
  }

  async resumePlayer() {
    console.warn('yyt resumePlayer isPlaying ' +  this.isPlaying + " avPlayer.state " + this.avPlayer!.state);
    if (this.avPlayer && !this.isPlaying && this.avPlayer.state === 'prepared' || this.avPlayer!.state === 'paused' ||
      this.avPlayer!.state === 'playing') {
      try {
        console.warn('yyt resumePlayer start play');
        await this.avPlayer!.play();
        let playbackState:avSession.AVPlaybackState= {
          state: avSession.PlaybackState.PLAYBACK_STATE_PLAY,
        };
        await this.session?.setAVPlaybackState(playbackState);

      } catch (error) {
        console.error(`Failed to resume AVPlayer: ${error}`);
      }
    } else if (!this.avPlayer) {
      console.warn('AVPlayer is not initialized.');
    } else if (this.isPlaying) {
      console.warn('Player is already playing.');
    }
  }

  async releasePlayer() {
    if (this.avPlayer) {
      if (this.isPlaying) {
        await this.avPlayer.stop();
      }
      await this.avPlayer.release();
      this.avPlayer = null;
      this.isPlaying = false;
      console.info('AVPlayer released.');
    } else {
      console.warn('AVPlayer is not initialized, nothing to release.');
    }
  }

  build() {
    Column() {

      RelativeContainer() {
        if (this.isLoading) {
          LoadingProgress()
            .color(Color.White)
            .backgroundColor(Color.Black)
            .layoutWeight(1)
            .width(80)
            .height(80)
            .borderRadius(40)
            .alignRules({
              center: { anchor: '__container__', align: VerticalAlign.Center },
              middle: { anchor: '__container__', align: HorizontalAlign.Center }
            })
            .margin({ left: 5, top: 30 })
        } else {
          Image(this.isPlaying ? this.pauseIcon : this.playIcon)
            .width(40)
            .height(40)
            .objectFit(ImageFit.Contain)
            .margin({ left: 5, top: 25 })
            .alignRules({
              center: { anchor: '__container__', align: VerticalAlign.Center },
              middle: { anchor: '__container__', align: HorizontalAlign.Center }
            })
            .onClick(() => {
              if (!this.isPlaying) {
                this.audioPlayerPlay();
                this.startContinuousTask();
              } else {
                this.audioPlayerPause();
                this.stopContinuousTask();
              }
            })
        }
      }.backgroundColor('#ff00155d')

    }
  }
}