if [[ -n ${BASH_VERSION:-} && $- == *i* && -t 1 ]]; then
    PS1='\[\e[1;37m\]\u@\h\[\e[0m\] \w \$ '
    if [[ ${FEMFETCH_PID:-} != "$$" && ! -e "$HOME/.config/femarch/quiet" ]]; then
        FEMFETCH_PID=$$
        femfetch
    fi
fi
