
if !exists('g:zf_git_extra_config')
    let g:zf_git_extra_config = [
                \   'git config core.filemode false',
                \   'git config core.autocrlf false',
                \   'git config core.safecrlf true',
                \   'git config core.quotepath false',
                \ ]
endif

let s:ZFGitPrepare_savedPwd = {}
let s:ZFGitPrepare_savedPwdPredict = {}

" store temporary git password
function! ZFGitPwdSet(git_remoteurl, git_user_name, git_user_pwd)
    if empty(git_user_pwd)
        unlet s:ZFGitPrepare_savedPwd[git_user_name . ':' . git_remoteurl]
        unlet s:ZFGitPrepare_savedPwdPredict[git_user_name]
    else
        let s:ZFGitPrepare_savedPwd[git_user_name . ':' . git_remoteurl] = git_user_pwd
        let s:ZFGitPrepare_savedPwdPredict[git_user_name] = git_user_pwd
    endif
endfunction

" prepare necessary git info
" options:
"   module : module name, ZFGit by default
"   needPwd : whether need pwd, false by default
"   confirm : whether need confirm, true by default
"   extraInfo : extra info when confirm, empty by default
"   extraChoice : [
"     {
"       'key' : 'xxx',
"       'hint' : 'xxx',
"       'needPwd' : '-1/0/1',
"     },
"     ...
"   ]
" return empty or:
"   choice : y/extraChoice_key
"   git_remoteurl
"   git_pushurl
"   git_user_email
"   git_user_name
"   git_user_pwd
function! ZFGitPrepare(options)
    let module = get(a:options, 'module', 'ZFGit')
    let needPwd = get(a:options, 'needPwd', 0)
    let confirm = get(a:options, 'confirm', 1)
    let extraInfo = get(a:options, 'extraInfo', {})
    let extraChoice = get(a:options, 'extraChoice', [])
    let ret = ZFGitGetInfo()
    if empty(ret)
        return {}
    endif
    let choice = 'y'
    if ret.git_remotetype == 'ssh'
        let needPwd = 0
    endif
    let needPwdExtra = -1

    if !empty(ret.git_user_name)
        let ret.git_user_pwd = get(s:ZFGitPrepare_savedPwd, ret.git_user_name . ':' . ret.git_remoteurl, ret.git_user_pwd)
        if empty(ret.git_user_pwd)
            let ret.git_user_pwd = get(s:ZFGitPrepare_savedPwdPredict, ret.git_user_name, ret.git_user_pwd)
        endif
    endif
    let reInput = 0
    while 1
        if reInput || empty(ret.git_user_email)
            let reInput = 1
            redraw
            call inputsave()
            let ret.git_user_email = input('[' . module . '] input email: ', ret.git_user_email)
            call inputrestore()
            if empty(ret.git_user_email)
                break
            endif
        endif
        if reInput || empty(ret.git_user_name)
            let reInput = 1
            redraw
            call inputsave()
            let ret.git_user_name = input('[' . module . '] input user name: ', ret.git_user_name)
            call inputrestore()
            if empty(ret.git_user_name)
                break
            endif
        endif
        if needPwd && reInput
            redraw
            call inputsave()
            let ret.git_user_pwd = inputsecret('[' . module . '] input user pwd: ', ret.git_user_pwd)
            call inputrestore()
            if empty(ret.git_user_pwd)
                let ret.git_user_email = ''
                let ret.git_user_name = ''
                break
            endif
        endif

        if confirm
            redraw
            let items = [
                        \   ['repo', ZFGitGetRemoteUrl()],
                        \   ['branch', ZFGitGetCurBranch()],
                        \   ['', ''],
                        \   ['email', ret.git_user_email],
                        \   ['user', ret.git_user_name],
                        \ ]
            if needPwd
                let pwdFix = ret.git_user_pwd
                if len(pwdFix) > 3
                    let pwdFix = strpart(pwdFix, 0, 3) . repeat('*', len(pwdFix) - 3)
                endif
                call add(items, ['pwd', pwdFix])
            endif
            if !empty(extraInfo)
                call add(items, ['', ''])
                for key in keys(extraInfo)
                    call add(items, [key, extraInfo[key]])
                endfor
            endif

            echo '[' . module . '] process with these info?'
            call add(items, ['', ''])
            call s:alignedEcho(items)

            let choiceHint = '(y)es / (n)o / (e)dit'
            if !empty(extraChoice)
                for item in extraChoice
                    let choiceHint .= ' / ' . item['hint']
                endfor
            endif
            echo choiceHint . ': '
            let c = nr2char(getchar())
            let needPwdExtra = -1
            let extraChoiceMatch = ''
            for item in extraChoice
                if c == item['key']
                    let extraChoiceMatch = c
                    let needPwdExtra = get(item, 'needPwd', -1)
                    break
                endif
            endfor
            if c == 'e'
                let reInput = 1
                continue
            elseif extraChoiceMatch != ''
                let choice = extraChoiceMatch
            elseif c != 'y'
                let ret.git_user_email = ''
                let ret.git_user_name = ''
                break
            endif
        endif

        if (needPwd && needPwdExtra != 0) && empty(ret.git_user_pwd)
            redraw
            call inputsave()
            let ret.git_user_pwd = inputsecret('[' . module . '] input user pwd: ', ret.git_user_pwd)
            call inputrestore()
            if empty(ret.git_user_pwd)
                let ret.git_user_email = ''
                let ret.git_user_name = ''
                break
            endif
        endif

        break
    endwhile

    redraw
    if empty(ret.git_user_email) || empty(ret.git_user_name)
        echo '[' . module . '] canceled'
        return {}
    endif

    if empty(get(g:, 'zf_git_user_email', '')) || empty(get(g:, 'zf_git_user_name', ''))
        let g:zf_git_user_email = ret.git_user_email
        let g:zf_git_user_name = ret.git_user_name
        if !empty(ret.git_user_pwd)
            let g:zf_git_user_token = ret.git_user_pwd
        else
            unlet g:zf_git_user_token
        endif
    endif

    if needPwd && needPwdExtra != 0
        let s:ZFGitPrepare_savedPwd[ret.git_user_name . ':' . ret.git_remoteurl] = ret.git_user_pwd
        let s:ZFGitPrepare_savedPwdPredict[ret.git_user_name] = ret.git_user_pwd
    endif

    return extend({
                \   'choice' : choice,
                \ }, ret)
endfunction
" [[key0,value0], [key1,value1], ...]
function! s:alignedEcho(items)
    let maxKeyLen = 0
    for item in a:items
        if len(item[0]) > maxKeyLen
            let maxKeyLen = len(item[0])
        endif
    endfor
    for item in a:items
        if empty(item[0]) && empty(item[1])
            echo ' '
        else
            echo '  ' . item[0] . repeat(' ', maxKeyLen - len(item[0])) . ': ' . item[1]
        endif
    endfor
endfunction

function! ZFGitGetRemoteUrl()
    let url = ZFGitCmd('git remote get-url --all origin')
    let url = substitute(url, '[\r\n]', '', 'g')
    " ^[a-z]+://
    if match(url, '^[a-z]\+://') < 0
        " old git has no `get-url`

        " http:
        "   origin\thttps://github.com/xxx/xxx (fetch)
        "   origin\thttps://github.com/xxx/xxx (push)
        "
        " ssh:
        "   origin  root@192.168.xx.xx:/path/sample (fetch)
        "   origin  root@192.168.xx.xx:/path/sample (push)
        let remote = ZFGitCmd('git remote -v')
        " (?<=origin[ \t]+)[^ \t]+(?=[ \t]+\(push\))
        let url = matchstr(remote, '\%(origin[ \t]\+\)\@<=[^ \t]\+\%([ \t]\+(push)\)\@=')
    endif
    return substitute(url, '://.\+@', '://', '')
endfunction

function! ZFGitGetCurBranch()
    let ret = substitute(ZFGitCmd('git rev-parse --abbrev-ref HEAD'), '[\r\n]', '', 'g')
    if v:shell_error == 0
        return ret
    else
        return ''
    endif
endfunction

function! ZFGitGetAllLocalBranch()
    let ret = []
    for line in split(ZFGitCmd('git branch'), "\n")
        " * (HEAD detached at bbb3ec7)
        " ^\* \(.*\)$
        if match(line, '^\* (.*)$') >= 0
            continue
        endif
        " * master
        " ^\*? *
        let line = substitute(line, '^\*\= *', '', '')
        if !empty(line) && index(ret, line) < 0
            call add(ret, line)
        endif
    endfor
    return ret
endfunction

function! ZFGitGetAllRemoteBranch()
    let ret = []
    for line in split(ZFGitCmd('git branch -r'), "\n")
        " origin/HEAD -> origin/master
        " .*\-> *
        let line = substitute(line, '.*\-> *', '', '')
        " ^ *origin\/
        let line = substitute(line, '^ *origin\/', '', '')
        if !empty(line) && index(ret, line) < 0
            call add(ret, line)
        endif
    endfor
    return ret
endfunction

function! ZFGitGetAllBranch()
    let tmp = {}
    for item in ZFGitGetAllLocalBranch()
        let tmp[item] = 1
    endfor
    for item in ZFGitGetAllRemoteBranch()
        let tmp[item] = 1
    endfor
    return sort(keys(tmp))
endfunction

function! ZFGitGetCurCommit()
    let ret = ZFGitCmd('git log -1 --format=format:"%H"')
    if v:shell_error == 0 && !empty(ret)
        return substitute(ret, '[\r\n]', '', 'g')
    else
        return ''
    endif
endfunction

function! ZFGitGetRemoteType(remoteUrl)
    " https?://
    if match(a:remoteUrl, 'https\=://') >= 0
        return 'http'
    else
        return 'ssh'
    endif
endfunction

function! ZFGitCheckSsh(url)
    if ZFGitGetRemoteType(a:url) != 'ssh'
        return 0
    endif

    redraw | echo 'checking whether ssh repo... ' . a:url

    " Fetching origin
    " Host key verification failed.
    " fatal: Could not read from remote repository.
    "
    " Please make sure you have the correct access rights
    " and the repository exists.
    " error: Could not fetch origin
    let tryFetch = ZFGitCmd('git fetch --all')
    if v:shell_error == '0'
        return 0
    endif

    let fetchHint = '    ' . tryFetch
    let fetchHint = substitute(fetchHint, '[\r\n]\+$', '', 'g')
    let fetchHint = substitute(fetchHint, '\([\r\n]\+\)', '\1    ', 'g')

    redraw
    let hint = "NOTE: ssh repo detected:"
    let hint .= "\n    " . a:url
    let hint .= "\n"
    let hint .= "\nfetch hint:"
    let hint .= "\n" . fetchHint
    let hint .= "\n"
    let hint .= "\nthere's no way to quick push without proper ssh key"
    let hint .= "\ntypically this is what you should do:"
    let hint .= "\n    ssh-keygen"
    let hint .= "\n    ssh-copy-id -i ~/.ssh/id_rsa.pub -p 22 YourServerUserName@YourServerDomain"
    let hint .= "\n"
    let hint .= "\nif you are sure it's setup properly"
    let hint .= "\n  (`git fetch --all` does not require password)"
    let hint .= "\nenter `got it` to continue: "
    call inputsave()
    let input = input(hint)
    call inputrestore()
    if input != 'got it'
        redraw
        echo 'canceled'
        return 1
    endif
    return 0
endfunction

function! ZFGitConfigGet(cmd)
    let ret = substitute(ZFGitCmd(a:cmd), '[\r\n]', '', 'g')
    if ret == '='
        return ''
    else
        return ret
    endif
endfunction

function! ZFGitGetInfo()
    let ret = s:ZFGitGetInfo()
    if ret.git_remotetype != 'ssh'
        let pos = match(ret.git_remoteurl, '://') + len('://')
        " http://user:pwd@github.com/user/repo
        let ret.git_pushurl = strpart(ret.git_remoteurl, 0, pos) . ret.git_user_name . ':' . ret.git_user_pwd . '@' . strpart(ret.git_remoteurl, pos)
    else
        let ret.git_pushurl = ret.git_remoteurl
    endif
    return ret
endfunction
function! s:ZFGitGetInfo()
    let ret = {
                \   'git_remoteurl' : '',
                \   'git_pushurl' : '',
                \   'git_remotetype' : '',
                \   'git_user_email' : '',
                \   'git_user_name' : '',
                \   'git_user_pwd' : '',
                \ }

    let ret.git_remoteurl = ZFGitGetRemoteUrl()
    if empty(ret.git_remoteurl)
        return ret
    endif
    let ret.git_remotetype = ZFGitGetRemoteType(ret.git_remoteurl)

    for userSetting in get(g:, 'zf_git', [])
        if !empty(get(userSetting, 'repo', ''))
            if ret.git_remoteurl != userSetting['repo']
                continue
            endif
        elseif !empty(get(userSetting, 'repo_regexp', ''))
            if match(ret.git_remoteurl, userSetting['repo_regexp']) < 0
                continue
            endif
        else
            continue
        endif
        let ret.git_user_email = get(userSetting, 'git_user_email', '')
        let ret.git_user_name = get(userSetting, 'git_user_name', '')
        let ret.git_user_pwd = get(userSetting, 'git_user_pwd', '')
        if !empty(ret.git_user_email) && !empty(ret.git_user_name)
            if empty(ret.git_user_pwd) && ret.git_user_email == get(g:, 'zf_git_user_email', '') && ret.git_user_name == get(g:, 'zf_git_user_name', '')
                let ret.git_user_pwd = get(g:, 'zf_git_user_token', '')
            endif
            return ret
        endif
    endfor

    let ret.git_user_email = ZFGitConfigGet('git config --local user.email')
    let ret.git_user_name = ZFGitConfigGet('git config --local user.name')
    if !empty(ret.git_user_email) && !empty(ret.git_user_name)
        if ret.git_user_email == get(g:, 'zf_git_user_email', '') && ret.git_user_name == get(g:, 'zf_git_user_name', '')
            let ret.git_user_pwd = get(g:, 'zf_git_user_token', '')
        endif
        return ret
    endif

    let ret.git_user_email = get(g:, 'zf_git_user_email', '')
    let ret.git_user_name = get(g:, 'zf_git_user_name', '')
    if !empty(ret.git_user_email) && !empty(ret.git_user_name)
        let ret.git_user_pwd = get(g:, 'zf_git_user_token', '')
        return ret
    endif

    let ret.git_user_email = ZFGitConfigGet('git config --global user.email')
    let ret.git_user_name = ZFGitConfigGet('git config --global user.name')
    if !empty(ret.git_user_email) && !empty(ret.git_user_name)
        if ret.git_user_email == get(g:, 'zf_git_user_email', '') && ret.git_user_name == get(g:, 'zf_git_user_name', '')
            let ret.git_user_pwd = get(g:, 'zf_git_user_token', '')
        endif
        return ret
    endif

    return ret
endfunction

function! ZFGitCmd(cmd)
    if exists('g:ZFGitCmd_log')
        let startTime = reltime()
        let ret = system(a:cmd)
        let costTime = float2nr(reltimefloat(reltime(startTime, reltime())) * 1000)
        call add(g:ZFGitCmd_log, printf("%s\t%s\t%s\t%s", v:shell_error, costTime, a:cmd, join(split(ret, "\n"), '\\n')))
        return ret
    else
        return system(a:cmd)
    endif
endfunction

" ============================================================
function! ZFGitGetAllConflictFiles(...)
    let param = get(a:, 1, {})
    if type(param) == type('')
        let gitShortStatusList = split(param, "\n")
    elseif type(param) == type([])
        let gitShortStatusList = param
    else
        let gitShortStatusList = split(ZFGitCmd('git status -s'), "\n")
    endif

    let conflictFiles = []
    " https://git-scm.com/docs/git-status#_short_format
    "
    " XY PATH
    " XY ORIG_PATH -> PATH
    for line in gitShortStatusList
        " ^[ \t]*(U.|.U)[ \t]+
        if match(line, '^[ \t]*\(U.\|.U\)[ \t]\+') < 0
            continue
        endif
        let file = substitute(line, '^[ \t]*\(U.\|.U\)[ \t]\+', '', '')

        " [ \t]+->[ \t]+
        if match(file, '[ \t]\+->[ \t]\+') >= 0
            call s:checkConflict(substitute(file, '[ \t]\+->[ \t]\+.*', '', ''), conflictFiles)
            call s:checkConflict(substitute(file, '.*[ \t]\+->[ \t]\+', '', ''), conflictFiles)
        else
            call s:checkConflict(file, conflictFiles)
        endif
    endfor
    return conflictFiles
endfunction
function! s:checkConflict(file, conflictFiles)
    let file = a:file

    " ^[ \t]*"
    let file = substitute(file, '^[ \t]*"', '', '')
    " "[ \t]*$
    let file = substitute(file, '"[ \t]*$', '', '')

    if !empty(file) && filereadable(file)
        call add(a:conflictFiles, file)
    endif
endfunction

" ============================================================
" ArgLead: aa/b
" line: aa/bb/cc
" to: aa/bb, instead: aa/bb/cc
function! ZFGitPathCompleteFix(line, ArgLead)
    if !empty(a:ArgLead)
                \ && match(a:line, '\V\^' . a:ArgLead) < 0
        return ''
    endif

    let match = matchstr(a:line, '\V\^' . a:ArgLead)
    let tail = strpart(a:line, len(match))
    let pos = match(tail, '/')
    if pos < 0
        return a:line
    else
        return match . strpart(tail, 0, pos + 1)
    endif
endfunction

function! ZFGitCmdComplete_branch(ArgLead, CmdLine, CursorPos)
    let ret = {}
    for item in ZFGitCmdComplete_branch_local(a:ArgLead, a:CmdLine, a:CursorPos)
        let ret[item] = 1
    endfor
    for item in ZFGitCmdComplete_branch_remote(a:ArgLead, a:CmdLine, a:CursorPos)
        let ret[item] = 1
    endfor
    return sort(keys(ret))
endfunction

function! ZFGitCmdComplete_branch_remote(ArgLead, CmdLine, CursorPos)
    let ret = []
    for branch in ZFGitGetAllRemoteBranch()
        let tmp = ZFGitPathCompleteFix(branch, a:ArgLead)
        if !empty(tmp)
            call add(ret, tmp)
        endif
    endfor
    return ret
endfunction

function! ZFGitCmdComplete_branch_local(ArgLead, CmdLine, CursorPos)
    let ret = []
    for branch in ZFGitGetAllLocalBranch()
        let tmp = ZFGitPathCompleteFix(branch, a:ArgLead)
        if !empty(tmp)
            call add(ret, tmp)
        endif
    endfor
    return ret
endfunction

function! ZFGitCmdComplete_file(ArgLead, CmdLine, CursorPos)
    let files = split(ZFGitCmd('git ls-files --full-name'), "\n")
    if empty(files) || v:shell_error != '0'
        return []
    endif
    let ret = {}
    for file in files
        if !empty(a:ArgLead)
                    \ && match(file, '^' . file . '.*') < 0
            continue
        endif
        let tmp = ZFGitPathCompleteFix(file, a:ArgLead)
        if !empty(tmp)
            let ret[tmp] = 1
        endif
    endfor
    return sort(keys(ret))
endfunction

function! ZFGitCmdComplete_changedPath(ArgLead, CmdLine, CursorPos)
    let statuses = ZFGitCmd('git status -s')
    if empty(statuses) || v:shell_error != '0'
        return []
    endif
    let ret = {}
    for status in split(statuses, "\n")
        if len(status) <= 3
            continue
        endif
        " ^.{2} "?(.+)[\/"]*$
        let file = substitute(status, '^.\{2} "\=\(.\+\)[\/"]*$', '\1', '')
        if file == status
            continue
        endif
        let tmp = ZFGitPathCompleteFix(file, a:ArgLead)
        if !empty(tmp)
            let ret[tmp] = 1
        endif
    endfor
    return sort(keys(ret))
endfunction

" ============================================================
" return: {
"     'symlink path' : 'original path',
" }
function! ZFGitSymlinkGetAll()
    let ret = {}
    if (has('win32') || has('win64')) && !has('unix')
        for f in split(ZFGitCmd('dir /AL /S /B'), "\n")
            let ck = fnamemodify(f, ':.')
            if !isdirectory(ck)
                continue
            endif
            let exist = 0
            for t in keys(ret)
                if match(ck, substitute(t, '\\', '\\\\', 'g') . '\>') == 0
                    let exist = 1
                    break
                endif
            endfor
            if !exist
                let ret[ck] = resolve(ck)
            endif
        endfor
    else
        for f in split(ZFGitCmd('find . -type l'), "\n")
            if isdirectory(f)
                let t = fnamemodify(f, ':.')
                let ret[t] = resolve(t)
            endif
        endfor
    endif
    return ret
endfunction
function! ZFGitSymlinkCheck(allSymlink, ck)
    let ck = fnamemodify(a:ck, ':.')
    if empty(ck) || ck == '.' || ck == '..'
        return 0
    endif
    let ckLen = len(ck)
    for f in keys(a:allSymlink)
        let len = len(f)
        if ckLen == len
            if ck == f
                return 1
            endif
        elseif ckLen > len
            if strpart(ck, 0, len) == f && (ck[len] == '/' || ck[len] == '\')
                return 1
            endif
        endif
    endfor
    return 0
endfunction

" option: {
"   'filter' : 1/0, // whether apply g:ZFGitRepoFilter
"   'followSymlink' : 1/0, // whether follow symlink
" }
" return: array of all valid git root path
function! ZFGitRepoList(...)
    let option = get(a:, 1, {})
    let filter = get(option, 'filter', 1)
    let followSymlink = get(option, 'followSymlink', 1)

    if (has('win32') || has('win64')) && !has('unix')
        let candidates = split(system('dir /s /ad /b ".git*" | findstr "\.git$"'), "\n")
    elseif executable('find')
        let candidates = split(system(printf('find %s . -type d -name ".git"', followSymlink ? '-L' : '')), "\n")
    else
        let candidates = split(glob('**/.git', 1), "\n")
    endif

    let ret = {}
    let allSymlink = ZFGitSymlinkGetAll()
    let absResolved = {}
    let filters = values(get(g:, 'ZFGitRepoFilter', {}))
    for path in candidates
        if !followSymlink && ZFGitSymlinkCheck(allSymlink, path)
            continue
        endif
        let path = resolve(path)
        if exists('ret[path]')
            continue
        endif

        " filter
        if filter
            let pathAbs = fnamemodify(path, ':p')
            let filterFlag = 0
            for T_filter in filters
                if type(T_filter) == type(function('type'))
                    let filterFlag = T_filter(pathAbs)
                else
                    let filterFlag = (match(pathAbs, T_filter) >= 0) ? 1 : 0
                endif
                if filterFlag
                    break
                endif
            endfor
            if filterFlag
                continue
            endif
        endif

        " [\/\\]*\.git
        let path = substitute(path, '[\/\\]*\.git', '', '')
        if empty(path)
            let path = '.'
        endif
        if !isdirectory(path)
            continue
        endif

        let ret[path] = 1
    endfor
    return keys(ret)
endfunction

" params: {
"   'listOption' : { // optional, filter option passed to ZFGitStatus
"     'all' : 0/1,
"     'filter' : 1/0,
"     'followSymlink' : 1/0,
"   },
"   'showRepoList' : '1/0, optional, whether show repo list to confirm',
"   'showRepoChanges' : '0/1, optional, whether show repo changes to confirm',
"   'actionHint' : 'optional, string or `string func(params, changes)` to show confirm hint before start',
"   'action' : 'func name or func(path, params, changes) to run',
"       // action must return:
"       //     {
"       //         'exitCode' : '0 or error code',
"       //         'output' : 'xxx',
"       //     }
"       // action can also be list of string to run, example:
"       //     ['let taskResult = YourAction(path, params, changes)']
"       // * `path/params/changes` already defined as normal var
"       // * `taskResult` must be defined as action result
"   'option' : {...}, // for impl to store option
" }
" return: {
"   'exitCode' : '',
"   'output' : '',
"   'task' : {
"     'repo path' : {
"       'exitCode' : '',
"       'output' : '',
"     },
"   },
" }
function! ZFGitBatchAction(params)
    let params = a:params

    redraw | echo 'checking repos under current dir...'
    silent! let changes = ZFGitStatus(get(a:params, 'listOption', {}))
    if empty(changes)
        redraw | echo 'no repos'
        return {
                    \   'exitCode' : 'ZF_NO_REPO',
                    \   'output' : 'no repos',
                    \   'task' : {},
                    \ }
    endif

    redraw
    let T_hint = get(params, 'actionHint', '')
    if !empty(T_hint)
        if type(T_hint) == type('')
            let hint = T_hint
        else
            let hint = T_hint(params, changes)
        endif
        if !empty(hint)
            if get(a:params, 'showRepoList', 1)
                let hintPrev = 'repo list:'
                for path in sort(keys(changes))
                    let hintPrev .= "\n    "
                    let hintPrev .= path
                    if get(a:params, 'showRepoChanges', 0)
                        for change in changes[path]
                            let hintPrev .= "\n        "
                            let hintPrev .= change
                        endfor
                    endif
                endfor
                let hintPrev .= "\n\n============================================================\n"
                let hint = hintPrev . hint
            endif

            let hint .= "\n"
            let hint .= "\nif you really know what you are doing,"
            let hint .= "\nenter `got it` to continue: "
            call inputsave()
            let input = input(hint)
            call inputrestore()
            if input != 'got it'
                redraw
                echo 'canceled'
                return {
                            \   'exitCode' : 'ZF_CANCELED',
                            \   'output' : 'canceled',
                            \   'task' : {},
                            \ }
            endif
        endif
    endif

    let pwdSaved = getcwd()
    let taskHint = []

    let exitCode = ''
    let task = {}

    for path in keys(changes)
        redraw
        let taskResult = {}
        let taskSuccess = 1
        try
            execute 'cd ' . substitute(path, ' ', '\\ ', 'g')
            if type(params['action']) == type('')
                let Fn_action = function(params['action'])
                let taskResult = Fn_action(path, params, changes)
            elseif type(params['action']) == type(function('function'))
                let Fn_action = params['action']
                let taskResult = Fn_action(path, params, changes)
            elseif type(params['action']) == type([])
                for actionCmd in params['action']
                    execute actionCmd
                endfor
            endif
        catch
            let taskResult = {
                        \   'exitCode' : 'ZF_ERROR',
                        \   'output' : printf('%s', v:exception),
                        \ }
            let taskSuccess = 0
        finally
            execute 'cd ' . substitute(pwdSaved, ' ', '\\ ', 'g')
        endtry
        if !empty(get(taskResult, 'output', ''))
            call add(taskHint, '============================================================')
            call add(taskHint, 'REPO: ' . path)
            call add(taskHint, taskResult['output'])
        endif
        let task[path] = taskResult
        if !taskSuccess
            if exitCode != ''
                let exitCode .= '_'
            endif
            let exitCode .= taskResult['exitCode']
            break
        endif
    endfor

    execute 'cd ' . substitute(pwdSaved, ' ', '\\ ', 'g')
    let taskHintText = join(taskHint, "\n")
    let @t = taskHintText
    redraw
    echo taskHintText
    return {
                \   'exitCode' : (exitCode == '' ? '0' : exitCode),
                \   'output' : taskHintText,
                \   'task' : task,
                \ }
endfunction

augroup ZFGitRepoProcess_augroup
    autocmd!
    autocmd User ZFGitRepoProcessStartEvent silent
    autocmd User ZFGitRepoProcessStopEvent silent
augroup END
function! ZFGitRepoProcessStart(gitInfo)
    let g:ZFGitRepoInfo = a:gitInfo
    doautocmd User ZFGitRepoProcessStartEvent
    call s:ZFGitRepoProcess(a:gitInfo, 'onRepoStart')
    unlet g:ZFGitRepoInfo
endfunction
function! ZFGitRepoProcessStop(gitInfo)
    let g:ZFGitRepoInfo = a:gitInfo
    doautocmd User ZFGitRepoProcessStopEvent
    call s:ZFGitRepoProcess(a:gitInfo, 'onRepoStop')
    unlet g:ZFGitRepoInfo
endfunction
function! s:ZFGitRepoProcess(gitInfo, key)
    for userSetting in get(g:, 'zf_git', [])
        if !empty(get(userSetting, 'repo', ''))
            if a:gitInfo.git_remoteurl != userSetting['repo']
                continue
            endif
        elseif !empty(get(userSetting, 'repo_regexp', ''))
            if match(a:gitInfo.git_remoteurl, userSetting['repo_regexp']) < 0
                continue
            endif
        else
            continue
        endif
        let Fn = get(userSetting, a:key, '')
        if empty(Fn)
            continue
        endif
        if type(Fn) == type('')
            let FnTmp = function(Fn)
            if !empty(FnTmp)
                call FnTmp(a:gitInfo)
            endif
        elseif type(Fn) == type(function('function'))
            call Fn(a:gitInfo)
        endif
    endfor
endfunction

