目录：
	01 - 介绍与相机专属说明

	02 - 安装

	03 - 常见问题

	04 - 链接、网址

	05 - GPL、许可证

	06 - uBASIC 版权声明


************************************


01 - 介绍

你好，

这是CHDK的简短readme。它只提供刚好够你上手所需的信息，更多资料请使用底部的链接。


CHDK是一个固件增强程序，可在多款佳能相机上运行。CHDK会在开机时被载入相机内存（手动或自动）。它在相机原生固件现有功能之外提供额外的功能。

CHDK不是永久性的固件升级：如何载入（手动或自动）由你决定，而且你随时都可以轻松将其移除。

主要功能：

    * 以RAW格式保存图像
    * 能够运行“脚本”来实现相机自动化
    * 实时直方图（RGB、混合、亮度以及每个RGB通道）
    * 斑马线模式（闪烁的高光和阴影以显示过曝/欠曝区域）
    * “常开”的全量程电池指示
    * 能够关闭自动暗帧减法
    * 压缩率更高的短片模式，并将最大视频文件尺寸翻倍
    * 曝光时间最长可达65秒
    * 曝光时间最短可达1/10,000秒
    * 能够将USB端口用作遥控触发输入

附加功能：

    * 景深(DOF)计算器
    * 文件浏览器
    * 文本阅读器
    * 日历
    * 一些有趣的小工具和游戏

我为什么要用CHDK？

    * 在原本不具备该能力的相机上获得RAW文件能力
    * 获得使用脚本的能力
    * 能够随时知道电池状态（而不只是在电量即将耗尽时）
    * 你想要或需要CHDK提供的任何其他增强功能

什么是脚本？脚本是Lua或uBASIC语言程序，让你能够在程序控制下操控相机的运行。它们已被用于增加或扩展相机的原生能力：更灵活的间隔拍摄、范围更宽的曝光补偿、扩展的包围曝光能力、闪电摄影等。更多细节见脚本相关页面。


*** 构建信息 ***
CHDK for sx220hs fw:101b compatible fw:101c 101e PID:12844
build:1.6.1-6355 date:Mon, 20 Jul 2026 09:50:12 +0200

*** 相机专属说明 ***
************************************
SX220 HS 说明
**************
 要进入CHDK <Alt>模式，请使用播放按钮。

 不支持双分区。
 可从FAT32启动

快捷键
*************
 在Alt模式下
 切换 RAW                 DISPLAY 键
 在半按快门拍摄模式下
 切换直方图               DOWN 键
 切换斑马线               MENU 键
 切换屏显(OSD)            RIGHT 键
 切换禁用强制             LEFT 键

特殊功能
****************
 延长视频时间2小时
 可选：打开电池仓门即启动

已知问题
************
 边缘叠加滤镜功能不可用

************************************
********************************

02 - 安装

要在你的佳能P&S相机上安装CHDK，你需要知道相机的型号和固件版本，以便获取适用于你相机的正确CHDK版本。如何确定这些信息的细节可以在这里找到：

http://chdk.fandom.com/wiki/Downloads


拿到适用于你相机的正确CHDK安装文件后，你需要用CHDK准备并加载相机的SD卡。最佳做法取决于你打算如何使用相机，以及你这台相机具体的上市日期。细节可以在这里找到：

http://chdk.fandom.com/wiki/Prepare_your_SD_card

正确加载CHDK后，你可以参阅下面一节了解如何使用CHDK。

****************************************

03 - 常见问题

1. CHDK是什么？

    CHDK并不只是单一的东西！CHDK这一名称指的是目前可用于许多（但并非全部）佳能PowerShot小型数码相机的自由软件，你可以把它加载到相机的存储卡上，从而极大增强相机的能力。

2. 我可能会对CHDK感兴趣吗？

    CHDK提供的增强能力最可能引起有经验的摄影师的兴趣——如果你认为你的佳能PowerShot相机已经具备你用不完的功能，那你大概不会对CHDK感兴趣。

3. 使用CHDK安全吗？

    是的，CHDK是实验性的，存在风险，但有成千上万的满意用户，因此通常可以认为是安全的。CHDK不会对你的相机做任何实际改动。如果你从存储卡上删除CHDK软件，或者选择不激活卡上的CHDK软件（或者取出并重新装入电池），相机将完全正常地工作——没有任何东西被改变过（也永远不会被改变），所以保修不受影响。

4. CHDK是如何工作的？

    CHDK利用控制相机的微处理器（每台数码相机都含有一个微处理器）充当可编程计算机，从而提供这些额外能力。

5. CHDK提供哪些额外能力？

    当前的额外能力分为六类：

        a. 增强的图像记录方式——你可以用RAW格式（以及JPEG）拍摄静态照片；对于视频影像，你可以获得更长的录制时间和更大的录制长度（1小时或2GB），以及大大扩展的压缩选项范围。
        b. LCD屏幕上额外的数据显示——直方图、电池寿命指示、景深等等。
        c. 相机本身不具备的额外拍摄设置——更长的曝光时间（最长65秒）、更快的快门速度（1/25,000秒，某些情况下更快）、自动包围曝光等。
        d. 相机能够运行存储在存储卡上的程序（“脚本”，用一种BASIC语言的微型版本编写）——这些程序让你可以设定相机在程序控制下执行一系列操作。例如，可以给相机编程，让它在对焦包围时拍摄多张照片，或者在检测到视野内某物移动或亮度变化时拍摄一张照片。
        e. 通过向USB端口发送信号来拍照，或启动存储卡上的程序——你可以用USB线缆遥控拍照。
        f. 能够做许多其他更有用（也更有趣）的事，例如充当存储卡的迷你文件浏览器、让你在LCD屏幕上玩游戏等。

6. 我还应该知道什么？

    世界各地的开发者仍在不断为CHDK添加新功能。由于利用相机微处理器这一思路非常灵活，不同的开发者做出了不同版本的CHDK，新功能也在持续开发中——例如，其中一个版本的CHDK具备辅助拍摄立体照片的功能，甚至允许两台相机同步同时拍照（精度优于0.1毫秒，前提是两台相机为同一型号）。

了解CHDK更多信息的最佳去处是关注CHDK wiki（ http://chdk.fandom.com/wiki/CHDK ）和CHDK用户论坛（ http://chdk.setepontos.com/ ）。




********************************

04 - 网址、链接


更多信息请访问以下链接：

CHDK 论坛：                     http://chdk.setepontos.com/index.php

CHDK Wiki：                     http://chdk.fandom.com/wiki/CHDK
CHDK Wiki 常见问题：            http://chdk.fandom.com/wiki/FAQ

CHDK 功能：                     http://chdk.fandom.com/wiki/CHDK_User_Manual#Introduction
CHDK 简介：                     http://chdk.fandom.com/wiki/CHDK_in_Brief
CHDK 用户快速入门指南：         http://chdk.fandom.com/wiki/CHDK_User_Quick_Start_Guide.pdf
CHDK 用户手册：                 http://chdk.fandom.com/wiki/CHDK_User_Manual
CHDK for Dummies（傻瓜书）：    http://chdk.fandom.com/wiki/CHDK_for_Dummies
CHDK 安装指南：                 http://chdk.fandom.com/wiki/File:CHDK_Installation_Guide.pdf

一页纸用户指南：                http://chdk.fandom.com/wiki/One_Page_Ultra-Quick_Users_Guide

准备你的SD卡：                  http://chdk.fandom.com/wiki/Prepare_your_SD_card




*********************************

05 - GPL


以下为 GPL 许可证原文，保持英文不作翻译

/*
 * This file is part of CHDK.
 * Copyright (C) 2008 The CHDK Team
 * CHDK - CHDK Wiki
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 2 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA,
 * 02110-1301  USA
 */

*********************************

06 - uBASIC 版权声明

CHDK包含Adam Dunkels uBASIC的一个修改版本。

以下声明适用于原始uBASIC代码：

以下为 uBASIC 原始代码的 BSD 许可证原文，保持英文不作翻译

Copyright (c) 2006, Adam Dunkels
All rights reserved.

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions
are met:
1. Redistributions of source code must retain the above copyright
   notice, this list of conditions and the following disclaimer.
2. Redistributions in binary form must reproduce the above copyright
   notice, this list of conditions and the following disclaimer in the
   documentation and/or other materials provided with the distribution.
3. Neither the name of the author nor the names of its contributors
   may be used to endorse or promote products derived from this software
   without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE AUTHOR AND CONTRIBUTORS ``AS IS'' AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE
ARE DISCLAIMED.  IN NO EVENT SHALL THE AUTHOR OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS
OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION)
HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY
OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF
SUCH DAMAGE.

