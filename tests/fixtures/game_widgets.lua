-- The game's own names for the Blueprint classes the Monitoring Stand panel touches: each class's variables
-- and Blueprint functions, copied from bpdump JSON of Palworld 1.0 (2026-12-11; kismet.py of Pak of Two). In
-- UE4SS a name a class lacks gives a dead object, not nil, so a guessed name fails only in game: the tests
-- build their stand-ins from this list and refuse any other name (2026-12-11, WorkInfo for
-- WBP_IngameMenu_Monitoring_WorkInfo left the whole screen vanilla in PK's first try).
return {
    WBP_IngameMenu_Monitoring_C = {
        -- Inherited from C++ (UCommonActivatableWidget), not in the Blueprint dump: GG calls it in game on the
        -- reward screen and the chest screen, same base class (src/ui.lua, src/chest_ui.lua).
        inherited = {'IsActivated'},
        variables = {'BP_PalRichTextBlock_WorkInfo', 'WBP_IngameMenu_Monitoring_WorkButton', 'WBP_IngameMenu_Monitoring_WorkButton1', 'WBP_IngameMenu_Monitoring_WorkButton2', 'WBP_IngameMenu_Monitoring_WorkButton3', 'WBP_IngameMenu_Monitoring_WorkInfo', 'WBP_IngameMenu_Monitoring_WorkInfo_1', 'WBP_IngameMenu_Monitoring_WorkInfo_2', 'WBP_IngameMenu_Monitoring_WorkInfo_3', 'WBP_Menu_btn', 'WorkHardLevel', 'WorkHardButtonMap', 'PalWorkHardModel', 'WorkInfos', 'IsHovering', 'WorkHardMsgIds'},
        functions = {'BP_GetDesiredFocusTarget', 'BndEvt__WBP_IngameMenu_Monitoring_WBP_Menu_btn_K2Node_ComponentBoundEvent_0_OnButtonClicked__DelegateSignature', 'Construct', 'DisplayCurrentWorkHardInfo', 'DisplayHoverWorkHardInfo', 'OnSetup', 'OnUpdateWorkHardType', 'RequestChangeHardWorkLevel', 'UpdateWorkHardInfo', 'UpdateWorkHardInfoPermission'},
    },
    WBP_IngameMenu_Monitoring_WorkButton_C = {
        variables = {'FocusBase', 'FocusFrame', 'Icon', 'Select', 'Text_Select', 'Text_Work', 'WBP_PalInvisibleButton', 'WorkHardLevel', 'WorkHardMsgIds', 'OnChangeHardWorkLevel', 'OnHover', 'OnUnhover'},
        functions = {'ActiveSelect', 'BndEvt__WBP_IngameMenu_Monitoring_WorkButton_WBP_PalInvisibleButton_K2Node_ComponentBoundEvent_0_CommonButtonBaseClicked__DelegateSignature', 'BndEvt__WBP_IngameMenu_Monitoring_WorkButton_WBP_PalInvisibleButton_K2Node_ComponentBoundEvent_1_CommonButtonBaseClicked__DelegateSignature', 'BndEvt__WBP_IngameMenu_Monitoring_WorkButton_WBP_PalInvisibleButton_K2Node_ComponentBoundEvent_2_CommonButtonBaseClicked__DelegateSignature', 'Construct', 'Destruct', 'OnChangeHardWorkLevel__DelegateSignature', 'OnHover__DelegateSignature', 'OnUnhover__DelegateSignature'},
    },
    WBP_IngameMenu_Monitoring_WorkInfo_C = {
        variables = {'Anm_TextColor', 'Text_Category', 'Text_Category_1', 'EffectID', 'EffectMsgIDs', 'EffectLevelMsgIDs'},
        functions = {'ChangeLevelText', 'Construct'},
    },
    WBP_OptionSettings_ListContentSlider_C = {
        variables = {'BP_PalTextBlock_Value', 'ProgressBar', 'Slider', 'CurrentValue', 'Min', 'Max', 'OnValueChanged', 'IsIntegerMode'},
        functions = {'AddConstantValue', 'AddPercent', 'BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_0_OnFloatValueChangedEvent__DelegateSignature', 'BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_1_OnMouseCaptureBeginEvent__DelegateSignature', 'BndEvt__WBP_OptionSettings_ListContentSlider_Slider_K2Node_ComponentBoundEvent_2_OnMouseCaptureEndEvent__DelegateSignature', 'Construct', 'OnValueChanged__DelegateSignature', 'PlayChangeValueSound', 'SetValue', 'SetValueInt'},
    },
    WBP_WorkSuitabilityPreference_CheckBox_0_C = {
        variables = {'Image_None', 'PalCheckBox', 'WBP_PalInvisibleButton_0', 'IsEnableCheckBox', 'OnCheckStateChanged', 'BindedSuitability', 'IsBattleSettingMode', 'OnHoveredCheckBox', 'bEnableOperation'},
        functions = {'BndEvt__WBP_WorkSuitabilityPreference_CheckBox_0_PalCheckBox_K2Node_ComponentBoundEvent_1_OnCheckBoxComponentStateChanged__DelegateSignature', 'BndEvt__WBP_WorkSuitabilityPreference_CheckBox_0_WBP_PalInvisibleButton_0_K2Node_ComponentBoundEvent_0_CommonButtonBaseClicked__DelegateSignature', 'BndEvt__WBP_WorkSuitabilityPreference_CheckBox_0_WBP_PalInvisibleButton_0_K2Node_ComponentBoundEvent_2_CommonButtonBaseClicked__DelegateSignature', 'GetBindedSuitability', 'IsBattleSettingCheckBox', 'OnCheckStateChanged__DelegateSignature', 'OnHoveredCheckBox__DelegateSignature', 'OnInitialized', 'SetCheckedState', 'SetEnableClick', 'SetOperationPermission', 'Setup', 'Setup_ForBattleSetting', 'UpdateOperationPermission'},
    },
}
