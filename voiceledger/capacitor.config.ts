import type { CapacitorConfig } from '@capacitor/cli';

/* 自带版：记账页和数据全部打包进 App 本地（webDir = www/），
 * 不加载任何线上地址，不依赖服务器。数据存手机本地 localStorage。 */
const config: CapacitorConfig = {
  appId: 'com.fhao.voiceledger',
  appName: '喵喵爱记账',
  webDir: 'www',
};

export default config;
