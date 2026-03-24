module Main exposing (main)

import Api.Activities as ActivitiesApi
import Api.Auth as AuthApi
import Api.Profile as ProfileApi
import Browser
import Browser.Navigation as Nav
import Components.Nav as NavBar
import Html exposing (Html, div, text)
import Html.Attributes exposing (class)
import Iso8601
import Json.Encode as Encode
import Pages.Activities as Activities
import Pages.AuthCallback as AuthCallback
import Pages.ForgotPassword as ForgotPassword
import Pages.Login as Login
import Pages.Profile as Profile
import Pages.ResetPassword as ResetPassword
import Pages.VerifyEmail as VerifyEmail
import Ports
import Task
import Time
import Types.Activity exposing (Activity, ActivityId)
import Types.Auth exposing (AuthState(..), Token)
import Types.User exposing (Profile, User)
import Url
import Url.Parser as Parser exposing ((</>), (<?>))
import Url.Parser.Query as Query


-- ── Model ─────────────────────────────────────────────────────────────────


type alias Flags =
    { token : Maybe String }


type Route
    = LoginRoute
    | AuthCallbackRoute (Maybe String)
    | VerifyEmailRoute String
    | ForgotPasswordRoute
    | ResetPasswordRoute String
    | ActivitiesRoute
    | ProfileRoute
    | NotFoundRoute


type RemoteData a
    = NotAsked
    | Loading
    | Failure String
    | Success a


type PageModel
    = LoginPage Login.Model
    | ActivitiesPage Activities.Model
    | ProfilePage Profile.Model
    | ForgotPasswordPage ForgotPassword.Model
    | ResetPasswordPage ResetPassword.Model
    | VerifyEmailPage VerifyEmail.Model
    | AuthCallbackPage
    | EmptyPage


type alias Model =
    { key : Nav.Key
    , route : Route
    , zone : Time.Zone
    , now : Time.Posix
    , authState : AuthState
    , activities : RemoteData (List Activity)
    , page : PageModel
    , apiBase : String
    }


-- ── Init ──────────────────────────────────────────────────────────────────


init : Flags -> Url.Url -> Nav.Key -> ( Model, Cmd Msg )
init flags url key =
    let
        route =
            parseRoute url

        model =
            { key = key
            , route = route
            , zone = Time.utc
            , now = Time.millisToPosix 0
            , authState = Unauthenticated
            , activities = NotAsked
            , page = EmptyPage
            , apiBase = ""
            }
    in
    ( model
    , Cmd.batch
        [ Task.perform GotZone Time.here
        , Task.perform GotNow Time.now
        , case flags.token of
            Just token ->
                ProfileApi.getMe model.apiBase token (mapResult GotMe)

            Nothing ->
                Nav.pushUrl key "/login"
        ]
    )


-- ── Routing ───────────────────────────────────────────────────────────────


routeParser : Parser.Parser (Route -> a) a
routeParser =
    Parser.oneOf
        [ Parser.map LoginRoute (Parser.s "login")
        , Parser.map ActivitiesRoute (Parser.s "activities")
        , Parser.map ProfileRoute (Parser.s "profile")
        , Parser.map ForgotPasswordRoute (Parser.s "forgot-password")
        , Parser.map AuthCallbackRoute
            (Parser.s "auth" </> Parser.s "callback" <?> Query.string "token")
        , Parser.map
            (\maybeToken -> VerifyEmailRoute (Maybe.withDefault "" maybeToken))
            (Parser.s "verify-email" <?> Query.string "token")
        , Parser.map
            (\maybeToken -> ResetPasswordRoute (Maybe.withDefault "" maybeToken))
            (Parser.s "reset-password" <?> Query.string "token")
        ]


parseRoute : Url.Url -> Route
parseRoute url =
    Maybe.withDefault NotFoundRoute (Parser.parse routeParser url)


-- ── Msg ───────────────────────────────────────────────────────────────────


type Msg
    = LinkClicked Browser.UrlRequest
    | UrlChanged Url.Url
    | GotZone Time.Zone
    | GotNow Time.Posix
    | GotMe (Result () ( User, Types.User.Profile ))
    | ActivitiesFetched (Result () (List Activity))
    | ActivityCreated (Result () Activity)
    | ActivitySaved (Result () ())
    | ActivityDeleted (Result () ()) ActivityId
    | LogOut
    | LoginMsg Login.Msg
    | ActivitiesMsg Activities.Msg
    | ProfileMsg Profile.Msg
    | ForgotPasswordMsg ForgotPassword.Msg
    | ResetPasswordMsg ResetPassword.Msg
    | VerifyEmailMsg VerifyEmail.Msg


-- ── Update ────────────────────────────────────────────────────────────────


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        LinkClicked (Browser.Internal url) ->
            ( model, Nav.pushUrl model.key (Url.toString url) )

        LinkClicked (Browser.External href) ->
            ( model, Nav.load href )

        UrlChanged url ->
            let
                route =
                    parseRoute url
            in
            routeToPage { model | route = route }

        GotZone zone ->
            ( { model | zone = zone }, Cmd.none )

        GotNow now ->
            ( { model | now = now }, Cmd.none )

        GotMe result ->
            case result of
                Ok ( user, profile ) ->
                    case model.authState of
                        LoadingUser token ->
                            let
                                newModel =
                                    { model | authState = Authenticated token user profile }
                            in
                            routeToPage newModel

                        _ ->
                            ( model, Cmd.none )

                Err _ ->
                    ( { model | authState = Unauthenticated }
                    , Cmd.batch
                        [ Ports.clearToken ()
                        , Nav.pushUrl model.key "/login"
                        ]
                    )

        ActivitiesFetched result ->
            case result of
                Ok list ->
                    ( { model | activities = Success list }, Cmd.none )

                Err _ ->
                    ( { model | activities = Failure "Failed to load activities." }, Cmd.none )

        ActivityCreated result ->
            case result of
                Ok activity ->
                    let
                        newList =
                            case model.activities of
                                Success list ->
                                    Success (activity :: list)

                                _ ->
                                    Success [ activity ]

                        newPage =
                            case model.page of
                                ActivitiesPage pageModel ->
                                    ActivitiesPage (Activities.update Activities.ModalClosed pageModel)

                                _ ->
                                    model.page
                    in
                    ( { model | activities = newList, page = newPage }, Cmd.none )

                Err _ ->
                    ( model, Cmd.none )

        ActivitySaved result ->
            case result of
                Ok _ ->
                    ( { model
                        | page =
                            case model.page of
                                ActivitiesPage pageModel ->
                                    ActivitiesPage (Activities.update Activities.ModalClosed pageModel)

                                _ ->
                                    model.page
                      }
                    , case model.authState of
                        Authenticated token _ _ ->
                            ActivitiesApi.listActivities model.apiBase token 500 (mapResult ActivitiesFetched)

                        _ ->
                            Cmd.none
                    )

                Err _ ->
                    ( model, Cmd.none )

        ActivityDeleted result activityId ->
            case result of
                Ok _ ->
                    let
                        newList =
                            case model.activities of
                                Success list ->
                                    Success (List.filter (\a -> a.id /= activityId) list)

                                other ->
                                    other

                        newPage =
                            case model.page of
                                ActivitiesPage pageModel ->
                                    ActivitiesPage (Activities.update Activities.ModalClosed pageModel)

                                _ ->
                                    model.page
                    in
                    ( { model | activities = newList, page = newPage }, Cmd.none )

                Err _ ->
                    ( model, Cmd.none )

        LogOut ->
            ( { model | authState = Unauthenticated, activities = NotAsked, page = EmptyPage }
            , Cmd.batch
                [ Ports.clearToken ()
                , Nav.pushUrl model.key "/login"
                ]
            )

        LoginMsg subMsg ->
            case model.page of
                LoginPage loginModel ->
                    let
                        updatedLogin =
                            Login.update subMsg loginModel
                    in
                    handleLoginMsg subMsg updatedLogin model

                _ ->
                    ( model, Cmd.none )

        ActivitiesMsg subMsg ->
            case model.page of
                ActivitiesPage pageModel ->
                    handleActivitiesMsg subMsg pageModel model

                _ ->
                    ( model, Cmd.none )

        ProfileMsg subMsg ->
            case model.page of
                ProfilePage pageModel ->
                    handleProfileMsg subMsg pageModel model

                _ ->
                    ( model, Cmd.none )

        ForgotPasswordMsg subMsg ->
            case model.page of
                ForgotPasswordPage pageModel ->
                    let
                        updated =
                            ForgotPassword.update subMsg pageModel
                    in
                    handleForgotPasswordMsg subMsg updated model

                _ ->
                    ( model, Cmd.none )

        ResetPasswordMsg subMsg ->
            case model.page of
                ResetPasswordPage pageModel ->
                    let
                        updated =
                            ResetPassword.update subMsg pageModel
                    in
                    handleResetPasswordMsg subMsg updated model

                _ ->
                    ( model, Cmd.none )

        VerifyEmailMsg subMsg ->
            case model.page of
                VerifyEmailPage pageModel ->
                    handleVerifyEmailMsg subMsg pageModel model

                _ ->
                    ( model, Cmd.none )


handleLoginMsg : Login.Msg -> Login.Model -> Model -> ( Model, Cmd Msg )
handleLoginMsg msg loginModel model =
    case msg of
        Login.SubmitLogin ->
            ( { model | page = LoginPage loginModel }
            , AuthApi.login model.apiBase loginModel.email loginModel.password
                (\r -> LoginMsg (Login.LoginResult (Result.mapError (\_ -> ()) r)))
            )

        Login.SubmitRegister ->
            ( { model | page = LoginPage loginModel }
            , AuthApi.register model.apiBase loginModel.email loginModel.password
                (\r -> LoginMsg (Login.RegisterResult (Result.mapError (\_ -> ()) r)))
            )

        Login.SubmitOtpRequest ->
            ( { model | page = LoginPage loginModel }
            , AuthApi.requestOtp model.apiBase loginModel.otpIdentifier loginModel.otpChannel
                (\r -> LoginMsg (Login.OtpRequestResult (Result.mapError (\_ -> ()) r)))
            )

        Login.SubmitOtpVerify ->
            ( { model | page = LoginPage loginModel }
            , AuthApi.verifyOtp model.apiBase loginModel.otpIdentifier loginModel.otpCode
                (\r -> LoginMsg (Login.OtpVerifyResult (Result.mapError (\_ -> ()) r)))
            )

        Login.LoginResult (Ok token) ->
            handleTokenReceived token model

        Login.OtpVerifyResult (Ok token) ->
            handleTokenReceived token model

        _ ->
            ( { model | page = LoginPage loginModel }, Cmd.none )


handleTokenReceived : String -> Model -> ( Model, Cmd Msg )
handleTokenReceived token model =
    ( { model | authState = LoadingUser token }
    , Cmd.batch
        [ Ports.saveToken token
        , ProfileApi.getMe model.apiBase token (mapResult GotMe)
        ]
    )


handleActivitiesMsg : Activities.Msg -> Activities.Model -> Model -> ( Model, Cmd Msg )
handleActivitiesMsg msg pageModel model =
    case msg of
        Activities.SaveActivity ->
            case model.page of
                ActivitiesPage activitiesModel ->
                    case activitiesModel.modalForm of
                        Just form ->
                            case form.editingId of
                                Nothing ->
                                    case ( model.authState, parseStartedAt form.startedAt ) of
                                        ( Authenticated token _ _, Just startedAt ) ->
                                            ( { model | page = ActivitiesPage pageModel }
                                            , ActivitiesApi.createActivity model.apiBase
                                                token
                                                { activityType = form.activityType
                                                , startedAt = startedAt
                                                , durationSecs = Activities.formDurationSecs form
                                                , distanceMeters = String.toFloat form.distanceMeters
                                                , calories = String.toInt form.calories
                                                , notes =
                                                    if String.isEmpty form.notes then
                                                        Nothing

                                                    else
                                                        Just form.notes
                                                }
                                                (mapResult ActivityCreated)
                                            )

                                        _ ->
                                            ( model, Cmd.none )

                                Just id_ ->
                                    case model.authState of
                                        Authenticated token _ _ ->
                                            ( { model | page = ActivitiesPage pageModel }
                                            , ActivitiesApi.updateActivity model.apiBase
                                                token
                                                id_
                                                { activityType = Just form.activityType
                                                , startedAt = parseStartedAt form.startedAt
                                                , durationSecs = Just (Activities.formDurationSecs form)
                                                , distanceMeters = String.toFloat form.distanceMeters
                                                , calories = String.toInt form.calories
                                                , notes =
                                                    if String.isEmpty form.notes then
                                                        Nothing

                                                    else
                                                        Just form.notes
                                                }
                                                (mapResult ActivitySaved)
                                            )

                                        _ ->
                                            ( model, Cmd.none )

                        Nothing ->
                            ( model, Cmd.none )

                _ ->
                    ( model, Cmd.none )

        Activities.DeleteActivity id_ ->
            case model.authState of
                Authenticated token _ _ ->
                    ( { model | page = ActivitiesPage (Activities.update msg pageModel) }
                    , ActivitiesApi.deleteActivity model.apiBase token id_
                        (\r -> ActivityDeleted (Result.mapError (\_ -> ()) r) id_)
                    )

                _ ->
                    ( model, Cmd.none )

        _ ->
            ( { model | page = ActivitiesPage (Activities.update msg pageModel) }, Cmd.none )


handleProfileMsg : Profile.Msg -> Profile.Model -> Model -> ( Model, Cmd Msg )
handleProfileMsg msg pageModel model =
    case msg of
        Profile.SaveClicked ->
            case model.authState of
                Authenticated token _ _ ->
                    let
                        updated =
                            Profile.update msg pageModel
                    in
                    ( { model | page = ProfilePage updated }
                    , Cmd.batch
                        [ ProfileApi.updateProfile model.apiBase
                            token
                            { displayName = Just updated.displayName
                            , preferredUnits = Just updated.preferredUnits
                            , phoneNumber =
                                if String.isEmpty updated.phoneNumber then
                                    Nothing

                                else
                                    Just updated.phoneNumber
                            }
                            (\r -> ProfileMsg (Profile.SaveResult (Result.mapError (\_ -> ()) r)))
                        , ProfileApi.updatePreferences model.apiBase
                            token
                            (Encode.object [ ( "first_day_of_week", Encode.string updated.firstDayOfWeek ) ])
                            (\_ -> ProfileMsg (Profile.SaveResult (Ok ())))
                        ]
                    )

                _ ->
                    ( model, Cmd.none )

        _ ->
            ( { model | page = ProfilePage (Profile.update msg pageModel) }, Cmd.none )


handleForgotPasswordMsg : ForgotPassword.Msg -> ForgotPassword.Model -> Model -> ( Model, Cmd Msg )
handleForgotPasswordMsg msg updated model =
    case msg of
        ForgotPassword.SubmitClicked ->
            ( { model | page = ForgotPasswordPage updated }
            , AuthApi.forgotPassword model.apiBase updated.email
                (\r -> ForgotPasswordMsg (ForgotPassword.SubmitResult (Result.mapError (\_ -> ()) r)))
            )

        _ ->
            ( { model | page = ForgotPasswordPage updated }, Cmd.none )


handleResetPasswordMsg : ResetPassword.Msg -> ResetPassword.Model -> Model -> ( Model, Cmd Msg )
handleResetPasswordMsg msg updated model =
    case msg of
        ResetPassword.SubmitClicked ->
            ( { model | page = ResetPasswordPage updated }
            , AuthApi.resetPassword model.apiBase updated.token updated.newPassword
                (\r -> ResetPasswordMsg (ResetPassword.SubmitResult (Result.mapError (\_ -> ()) r)))
            )

        _ ->
            ( { model | page = ResetPasswordPage updated }, Cmd.none )


handleVerifyEmailMsg : VerifyEmail.Msg -> VerifyEmail.Model -> Model -> ( Model, Cmd Msg )
handleVerifyEmailMsg msg _ model =
    case msg of
        VerifyEmail.VerifyResult (Ok token) ->
            handleTokenReceived token model

        VerifyEmail.VerifyResult (Err _) ->
            ( { model | page = VerifyEmailPage { status = VerifyEmail.Failure } }, Cmd.none )


routeToPage : Model -> ( Model, Cmd Msg )
routeToPage model =
    case model.route of
        LoginRoute ->
            ( { model | page = LoginPage Login.init }, Cmd.none )

        AuthCallbackRoute (Just token) ->
            ( { model | page = AuthCallbackPage, authState = LoadingUser token }
            , Cmd.batch
                [ Ports.saveToken token
                , ProfileApi.getMe model.apiBase token (mapResult GotMe)
                ]
            )

        AuthCallbackRoute Nothing ->
            ( { model | page = LoginPage Login.init }, Nav.pushUrl model.key "/login" )

        VerifyEmailRoute token ->
            ( { model | page = VerifyEmailPage VerifyEmail.init }
            , AuthApi.verifyEmail model.apiBase token
                (\r -> VerifyEmailMsg (VerifyEmail.VerifyResult (Result.mapError (\_ -> ()) r)))
            )

        ForgotPasswordRoute ->
            ( { model | page = ForgotPasswordPage ForgotPassword.init }, Cmd.none )

        ResetPasswordRoute token ->
            ( { model | page = ResetPasswordPage (ResetPassword.init token) }, Cmd.none )

        ActivitiesRoute ->
            case model.authState of
                Authenticated token _ profile ->
                    let
                        pageModel =
                            Activities.init model.zone profile.firstDayOfWeek model.now
                    in
                    ( { model | page = ActivitiesPage pageModel }
                    , case model.activities of
                        Success _ ->
                            Cmd.none

                        _ ->
                            ActivitiesApi.listActivities model.apiBase token 500 (mapResult ActivitiesFetched)
                    )

                _ ->
                    ( model, Nav.pushUrl model.key "/login" )

        ProfileRoute ->
            case model.authState of
                Authenticated _ user profile ->
                    ( { model | page = ProfilePage (Profile.init user profile) }, Cmd.none )

                _ ->
                    ( model, Nav.pushUrl model.key "/login" )

        NotFoundRoute ->
            ( model, Nav.pushUrl model.key "/activities" )


-- ── View ──────────────────────────────────────────────────────────────────


view : Model -> Browser.Document Msg
view model =
    { title = "Sports Log"
    , body =
        [ case model.authState of
            Authenticated _ user _ ->
                div [ class "app-layout" ]
                    [ NavBar.view user.email LogOut
                    , div [ class "page-container" ] [ viewPage model ]
                    ]

            _ ->
                div [ class "app-layout" ] [ viewPage model ]
        ]
    }


viewPage : Model -> Html Msg
viewPage model =
    case model.page of
        LoginPage loginModel ->
            Html.map LoginMsg (Login.view loginModel)

        ActivitiesPage pageModel ->
            let
                activities =
                    case model.activities of
                        Success list ->
                            list

                        _ ->
                            []
            in
            Html.map ActivitiesMsg (Activities.view pageModel activities)

        ProfilePage pageModel ->
            case model.authState of
                Authenticated _ user _ ->
                    Html.map ProfileMsg (Profile.view user pageModel)

                _ ->
                    text ""

        ForgotPasswordPage pageModel ->
            Html.map ForgotPasswordMsg (ForgotPassword.view pageModel)

        ResetPasswordPage pageModel ->
            Html.map ResetPasswordMsg (ResetPassword.view pageModel)

        VerifyEmailPage pageModel ->
            Html.map VerifyEmailMsg (VerifyEmail.view pageModel)

        AuthCallbackPage ->
            AuthCallback.view

        EmptyPage ->
            div [] [ text "Loading…" ]


-- ── Subscriptions ─────────────────────────────────────────────────────────


subscriptions : Model -> Sub Msg
subscriptions _ =
    Sub.none


-- ── Helpers ───────────────────────────────────────────────────────────────


mapResult : (Result () a -> msg) -> Result x a -> msg
mapResult toMsg result =
    toMsg (Result.mapError (\_ -> ()) result)


parseStartedAt : String -> Maybe Time.Posix
parseStartedAt str =
    Iso8601.toTime (str ++ ":00Z")
        |> Result.toMaybe


-- ── Main ──────────────────────────────────────────────────────────────────


main : Program Flags Model Msg
main =
    Browser.application
        { init = init
        , update = update
        , view = view
        , subscriptions = subscriptions
        , onUrlChange = UrlChanged
        , onUrlRequest = LinkClicked
        }
