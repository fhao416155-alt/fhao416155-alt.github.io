/* 中文（简体）词条 —— 基准语言，缺词条的语言会退回这里 */
(function (g) {
  var I = g.I18N || (typeof require !== 'undefined' ? require('./i18n.js') : null);
  I.add('zh', {
    app_title: '喵喵爱记账',
    // 语言选择
    lang_btn_aria: '语言', lang_title: '选择语言', lang_note: '相机、麦克风等系统权限提示的语言跟随手机的系统语言。',
    // 页签与导航
    tab_day: '每日', tab_week: '周统计', tab_month: '月统计', tab_year: '年统计', tab_settings: '设置',
    prev_day: '前一天', next_day: '后一天', prev: '上一个', next: '下一个', back_today: '回到今天',
    today: '今天', today_suffix: ' · 今天',
    // 日期
    date_fmt: '{m}月{d}日 {wd}', weekday_short: ['周日', '周一', '周二', '周三', '周四', '周五', '周六'],
    months_short: ['1月', '2月', '3月', '4月', '5月', '6月', '7月', '8月', '9月', '10月', '11月', '12月'],
    month_title: '{y}年{m}月', year_title: '{y}年', month_row: '{m}月', added_at: '{time} 录入',
    // 每日页
    day_count: '共 {n} 笔 · 总花费', list_title: '这一天的账 · 按记录时间排列', empty_day: '这一天还没有账',
    empty_hint: '按住上面的猫猫说话，喵一声就记上～',
    mic_aria: '按住说话', mic_hold: '按住说话', mic_listening: '正在听…松开记账',
    mic_denied: '麦克风没有被允许', mic_unavailable: '这个环境用不了语音，请用打字记账', mic_nothing: '没听清，再试一次',
    scan_aria: '拍小票记账', scan_hint: '拍小票',
    type_ph: '打字记账：电费 8500', type_btn: '记账', manual_toggle: '＋ 手动填金额记一笔',
    label_amount: '金额（¥）', label_note: '用途', note_ph: '如：午饭', label_category: '类别', label_date: '所属日期',
    add_btn: '记上',
    describe: '已记一笔：{what} {amt}（{when}）',
    // 编辑 / 补填
    edit_title: '这笔账', delete: '删除', cancel: '取消', save: '保存', skip: '算了',
    edit_raw_with: '原话：「{raw}」 · {time} 录入', fill_title: '没听出金额，补一下', fill_said: '你说的是：「{raw}」',
    deleted: '已删除', edited: '已改好', undo: '撤销', toast_add_photo: '加照片', toast_add_photo_aria: '给这笔加收据照片',
    // 照片
    photo_field_title: '收据照片（可选）', photo_cam: '拍照', photo_lib: '相册', photo_busy: '处理中…',
    photo_del_aria: '删除这张照片', photo_alt: '收据照片 {n}', photo_missing: '照片丢了', photo_label: '收据照片',
    photo_badge_title: '有收据照片', photo_badge_aria: '有收据照片，共 {n} 张',
    photo_unsaved: '这台设备存不了照片，照片只能临时保留', photo_perm: '没有相机/相册权限，请到 设置 里允许喵喵爱记账',
    photo_read_fail: '这张照片没能读出来，换一张试试', photo_max: '最多放 {n} 张照片', photo_save_fail: '有 {n} 张照片没存上（空间不够？），账已记',
    cam_prompt_header: '收据照片', cam_prompt_photo: '相册', cam_prompt_picture: '拍照',
    pv_close: '关闭', pv_prev: '上一张', pv_next: '下一张', pv_hint: '双指捏合或双击可放大', pv_cam: '拍照换', pv_lib: '相册换', pv_del: '删除这张',
    // 拍小票
    scan_title: '拍小票记账', scan_photo_alt: '小票照片', scan_note_label: '用途 / 店名', scan_save: '记账', scan_busy: '正在认小票…',
    scan_prompt_header: '拍小票',
    scan_state_ok: '认出合计 {amt}，请核对再记账', scan_state_noocr: '这台设备暂时不能认字，请手动填金额', scan_state_noamt: '没认出金额，请手动填一下',
    // 统计
    week_total: '本周总花费', month_total: '本月总花费', year_total: '今年总花费',
    month_avg: '日均 {avg} · 共 {n} 笔', year_avg: '月均 {avg}（按有账的月份算） · 共 {n} 笔',
    by_category: '按类别', by_day: '按天', by_month: '按月', none_yet: '暂无',
    view_day_aria: '查看{label}的账', view_month_aria: '查看{m}月统计',
    range_week: '本周的账', range_month: '本月的账', range_total: '（共 {n} 笔）',
    range_empty: '这段时间还没有账', range_empty_photo: '这段时间没有带照片的账', photo_filter: ' 只看有照片的（{n}）',
    // 预算
    b_set: '设置预算', b_set_hint: '设好后可以看到这个月还剩多少，快超了会提醒你', b_onlycat: '已设置分类预算，可在月统计里看进度', b_edit: '改预算',
    b_month_hint: '设好总预算和分类预算后，这里会显示进度', b_section: '预算', b_cat_section: '分类预算',
    b_state_over: '❗ 超了 {amt}', b_state_warn: '快超了', b_tail_left: '还剩 {amt}', b_tail_over: '超了 {amt}',
    b_text: '本月已花 {spent}／预算 {budget}，{tail}', b_cat_line: '已花 {spent}／{budget}（{pct}%），{tail}', b_daycat_line: '已花 {spent}／{budget}，{tail}',
    b_pace_none: '这个月已经没余额了，先省着点喵', b_pace: '每天还能花 {amt}（含今天还剩 {days} 天）',
    b_modal_title: '设置预算', b_monthly_label: '每月总预算（¥）', b_monthly_ph: '例如：150000',
    b_hint1: '不填就先不启用总预算。比如填 150000，就是一个月十五万。', b_cat_title: '分类预算（可不填）',
    b_hint2: '只给想管的类别填金额，比如吃饭 20000。不填的类别不提醒。', b_cat_label: '{name}（¥）', b_cat_ph: '不设',
    b_saved: '预算已保存', b_off: '已关掉预算',
    b_toast_over: '超出预算啦喵！', b_toast_warn: '这个月已经花了 {pct}%，省着点喵～',
    b_toast_cat_over: '{cat}超出预算啦喵！', b_toast_cat_warn: '{cat}已经花了 {pct}%，省着点喵～',
    // 订阅（3 天免费试用 → 月付自动续订）
    trial_left_d: '{d}天', trial_left_dh: '{d}天{h}小时', trial_left_h: '{h}小时', trial_left_soon: '不到 1 小时',
    sub_badge_none: '开始 {n} 天免费试用', sub_badge_expired: '订阅已到期 · 点我续订', sub_badge_retry: '付款有问题 · 点我查看',
    sub_badge_trial: '试用剩余 {left}', sub_badge_cancelled: '已取消 · 剩 {left}', sub_badge_grace: '付款有问题 · 请更新',
    pw_title_none: '高级会员 · 无限记账', pw_title_expired: '订阅结束啦，喵～', pw_title_retry: '扣款没有成功', pw_title_sub: '你是高级会员',
    pw_sub_none: '先免费试用 {n} 天，试用期内随时取消都不会扣款。', pw_sub_expired: '订阅已结束。旧账、统计和预算都还在，重新订阅后继续记新账。',
    pw_sub_retry: '上次扣款没有成功。请在 Apple ID 的付款方式里更新，Apple 会再试一次。旧账仍可查看。',
    pw_sub_trial: '免费试用中，还剩 {left}。试用结束前取消不会扣款。', pw_sub_active: '订阅有效，谢谢支持喵～', pw_sub_cancelled: '已取消自动续订，还可使用 {left}。',
    pw_sub_grace: '最近一次扣款没有成功，现在是宽限期，仍可使用。请更新付款方式。',
    pw_b1: '无限次记账：语音、打字、手动、拍小票', pw_b2: '随时取消，试用期内取消不扣款', pw_b3: '账目只存在你的手机里',
    pw_cta_trial: '开始 {n} 天免费试用', pw_cta_sub: '订阅 {price}/月', pw_price_loading: '正在获取价格…', pw_price_retry: '获取不到价格，点此重试',
    pw_fine_trial: '试用 {n} 天，之后 {price}/月自动续订。结束 24 小时前取消不扣款。费用记入 Apple ID。',
    pw_fine_sub: '{price}/月，自动续订。结束 24 小时前取消即可停止续订。费用记入 Apple ID。',
    pw_manage: '管理订阅 / 取消订阅', pw_restore: '恢复购买', pw_later: '以后再说', pw_busy: '处理中…',
    pw_gear_aria: '设置', pw_settings_title: '设置',
    pw_cancelled: '已取消，没有扣款', pw_pending: '正在等待批准，通过后会自动解锁', pw_err: '没有成功，请稍后再试',
    pw_restore_ok: '已恢复订阅，谢谢支持喵～', pw_restore_none: '没有找到可恢复的订阅', pw_restore_err: '恢复失败，请检查网络后再试',
    pw_no_native: '请在 iPhone 的 App 里订阅', pw_locked_toast: '订阅已结束，订阅后才能记新账',
    pw_thanks_title: '谢谢你！喵～', pw_thanks_trial: '免费试用开始啦，可以无限记账。试用结束前取消不会扣款。', pw_thanks_body: '订阅已生效，可以无限记账啦。', pw_thanks_btn: '继续记账',
    ver_line: '版本 {v}', dbg_on: '调试：已模拟订阅结束', dbg_off: '调试：已关闭模拟',
    pw_sub_section: '订阅', inv_title: '邀请好友 · 双方各得 1 个月免费',
    inv_locked: '付费订阅后解锁。免费试用期间不能使用。', inv_soon: '邀请码服务准备中，很快开放。', inv_offline: '暂时连不上邀请服务，稍后再试。', inv_loading: '加载中…',
    inv_my_code: '我的邀请码', inv_copy: '复制', inv_share: '分享', inv_share_text: '用我的邀请码 {code} 加入喵喵爱记账，付费后我们都能多得 1 个月免费！',
    inv_count: '已成功邀请 {n}/{max} 位', inv_enter_label: '填朋友的邀请码（只能填一次）', inv_enter_ph: '邀请码', inv_enter_btn: '确定',
    inv_window_left: '付费后 48 小时内可填，还剩 {h} 小时 {m} 分', inv_entered_done: '已使用过邀请码，不能再填。', inv_window_closed: '填码时间已过（付费后 48 小时），现在只能邀请别人。',
    inv_free_until: '有效期到 {date}', inv_claim: '领取 1 个月免费（可领 {n} 个）', inv_claim_soon: '领取 1 个月免费（即将开放）', inv_copied: '已复制', inv_enter_ok: '填写成功！双方各得 1 个月免费。',
    inv_err_invalid: '邀请码不对，再检查一下', inv_err_own: '不能填自己的邀请码', inv_err_full: '这个邀请码已经满了，换一个试试', inv_err_window: '已超过 48 小时，不能再填了',
    inv_err_used: '你已经填过邀请码了', inv_err_locked: '付费订阅后才能使用', inv_err_net: '没有成功，请稍后再试',
    // 分类
    cat_food: '吃饭', cat_transport: '交通', cat_shopping: '购物', cat_water: '水费', cat_electricity: '电费', cat_internet: '网费',
    cat_gas: '煤气费', cat_phone: '电话费', cat_entertainment: '娱乐', cat_medical: '医疗', cat_other: '其他'
  });
})(typeof window !== 'undefined' ? window : globalThis);
